import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'ask_maleva_models.dart';

/// One Server-Sent Event of `POST /api/ask-maleva/assistant` (AG-UI event types): its `type` and the whole JSON.
class AskEvent {
  const AskEvent(this.type, this.data);

  factory AskEvent.fromJson(Map<String, dynamic> m) => AskEvent(JsonRead.string(m['type']), m);

  final String type;
  final Map<String, dynamic> data;
}

/// Pressed Stop: the run was cancelled on the phone.
class AskStopped implements Exception {
  const AskStopped();

  @override
  String toString() => 'Stopped';
}

/// Reads an SSE byte stream: UTF-8 lines, `data:` lines joined until a blank line, each event's JSON decoded.
/// Events split across chunks and several events in one chunk both work; other lines (comments, `event:`, `id:`) and
/// data that is not a JSON object are skipped.
Stream<Map<String, dynamic>> sseEvents(Stream<List<int>> bytes) async* {
  final data = <String>[];
  Map<String, dynamic>? decode() {
    if (data.isEmpty) return null;
    final text = data.join('\n');
    data.clear();
    try {
      final v = jsonDecode(text);
      return v is Map<String, dynamic> ? v : null;
    } on FormatException {
      return null;
    }
  }

  await for (final line in bytes.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      final event = decode();
      if (event != null) yield event;
    } else if (line.startsWith('data:')) {
      final v = line.substring(5);
      data.add(v.startsWith(' ') ? v.substring(1) : v);
    }
  }
  final last = decode();
  if (last != null) yield last;
}

/// Ask Maleva on the shared Java API (change `ask-maleva`; the web page calls the same endpoints).
class AskMalevaApi {
  AskMalevaApi(this._dio, {required int Function() companyId, this.firstEventWait = const Duration(seconds: 10)})
      : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  /// No event on the stream within this time: ask again with `Accept: application/json`.
  final Duration firstEventWait;

  static const _assistantPath = '/api/ask-maleva/assistant';

  /// `POST /api/ask-maleva {question, language}`. The AI can take a few seconds.
  Future<AskAnswer> ask(String question, {String? language}) async {
    final Response<dynamic> response;
    try {
      response = await _dio.post<dynamic>('/api/ask-maleva',
          queryParameters: {'companyId': _companyId()},
          data: {'question': question, 'language': language ?? 'auto'},
          options: Options(receiveTimeout: const Duration(seconds: 90), sendTimeout: const Duration(seconds: 30)));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
    return AskAnswer.fromJava(JsonRead.map(JavaResponse.data(response.data)));
  }

  /// `POST /api/ask-maleva/assistant` with `Accept: text/event-stream`: the events as they arrive. The normal client,
  /// so the token, refresh on 401 and base URL are the same as every other call. An HTTP error (403) is thrown as an
  /// [ApiFailure] with the server's message.
  Stream<AskEvent> assistantEvents(String question, {String? language, CancelToken? cancelToken}) async* {
    final Response<ResponseBody> response;
    try {
      response = await _dio.post<ResponseBody>(_assistantPath,
          queryParameters: {'companyId': _companyId()},
          data: {'question': question, 'language': language ?? 'auto'},
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.stream,
            headers: {'Accept': 'text/event-stream'},
            receiveTimeout: const Duration(seconds: 180),
            sendTimeout: const Duration(seconds: 30),
          ));
    } on DioException catch (e) {
      throw await _failure(e);
    }
    final body = response.data;
    if (body == null) return;
    yield* sseEvents(body.stream).map(AskEvent.fromJson);
  }

  /// `POST /api/ask-maleva/assistant` with `Accept: application/json`: the same `ApiResponse` as the plain ask.
  Future<AskAnswer> assistantJson(String question, {String? language, CancelToken? cancelToken}) async {
    final Response<dynamic> response;
    try {
      response = await _dio.post<dynamic>(_assistantPath,
          queryParameters: {'companyId': _companyId()},
          data: {'question': question, 'language': language ?? 'auto'},
          cancelToken: cancelToken,
          options: Options(
            headers: {'Accept': 'application/json'},
            receiveTimeout: const Duration(seconds: 180),
            sendTimeout: const Duration(seconds: 30),
          ));
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) throw const AskStopped();
      throw JavaResponse.fromDio(e);
    }
    return AskAnswer.fromJava(JsonRead.map(JavaResponse.data(response.data)));
  }

  /// Asks the assistant: live steps through [onUpdate], then the answer. Falls back to [assistantJson] (no live steps)
  /// when the stream does not start (other than 401/403), no event arrives within [firstEventWait], or the stream ends
  /// without `RUN_FINISHED`. `RUN_ERROR` is thrown as an [ApiFailure]; cancelling [cancelToken] throws [AskStopped].
  Future<AskAnswer> askAssistant(String question,
      {String? language, CancelToken? cancelToken, void Function(AskLiveRun run)? onUpdate}) async {
    final streamToken = CancelToken();
    final run = AskLiveRun();
    final done = Completer<AskAnswer?>(); // null = ask again as JSON
    void finish(AskAnswer? a) {
      if (!done.isCompleted) done.complete(a);
    }

    void fail(Object e) {
      if (!done.isCompleted) done.completeError(e);
    }

    unawaited(cancelToken?.whenCancel.then((_) {
      streamToken.cancel();
      fail(const AskStopped());
    }));
    if (cancelToken?.isCancelled ?? false) throw const AskStopped();

    var gotEvent = false;
    final timer = Timer(firstEventWait, () {
      if (!gotEvent) finish(null);
    });
    final sub = assistantEvents(question, language: language, cancelToken: streamToken).listen(
      (e) {
        if (done.isCompleted) return;
        gotEvent = true;
        timer.cancel();
        final d = e.data;
        switch (e.type) {
          case 'STEP_STARTED':
            run.startStep(JsonRead.string(d['stepName']));
          case 'STEP_FINISHED':
            run.finishStep(JsonRead.string(d['stepName']), ok: d['ok'] == null || JsonRead.boolean(d['ok']));
          case 'TEXT_MESSAGE_CONTENT':
            run.addText(JsonRead.string(d['delta']));
          case 'RUN_FINISHED':
            final result = d['result'];
            return result is Map ? finish(AskAnswer.fromJava(JsonRead.map(result))) : finish(null);
          case 'RUN_ERROR':
            return fail(ApiFailure(JsonRead.stringOrNull(d['message']) ?? 'Maleva could not answer.'));
        }
        onUpdate?.call(run);
      },
      onError: (Object e) {
        final code = e is ApiFailure ? e.statusCode : null;
        if (cancelToken?.isCancelled ?? false) {
          fail(const AskStopped());
        } else if (code == 401 || code == 403) {
          fail(e);
        } else {
          finish(null);
        }
      },
      onDone: () => finish(null),
      cancelOnError: true,
    );

    final AskAnswer? answer;
    try {
      answer = await done.future;
    } finally {
      timer.cancel();
      streamToken.cancel();
      unawaited(sub.cancel());
    }
    if (answer != null) return answer;
    if (cancelToken?.isCancelled ?? false) throw const AskStopped();
    return assistantJson(question, language: language, cancelToken: cancelToken);
  }

  /// `POST /api/ask-maleva/{id}/wrong {note}`: the server's message (saved, or the SQL still to run).
  Future<String> markWrong(int id, String note) async {
    final Response<dynamic> response;
    try {
      response = await _dio.post<dynamic>('/api/ask-maleva/$id/wrong',
          queryParameters: {'companyId': _companyId()}, data: {'note': note});
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
    final body = response.data;
    return body is Map ? (JsonRead.stringOrNull(body['Message']) ?? 'Saved') : 'Saved';
  }

  /// A failed stream request: the server's JSON message when the error body (a byte stream here) has one.
  static Future<ApiFailure> _failure(DioException e) async {
    final body = e.response?.data;
    if (body is ResponseBody) {
      try {
        final text = await utf8.decoder.bind(body.stream).join().timeout(const Duration(seconds: 5));
        final json = jsonDecode(text);
        if (json is Map) {
          return JavaResponse.fromDio(DioException(
              requestOptions: e.requestOptions,
              type: e.type,
              response: Response<dynamic>(requestOptions: e.requestOptions, statusCode: e.response?.statusCode, data: json)));
        }
      } catch (_) {
        // no readable message: the status code below
      }
      return JavaResponse.fromDio(DioException(
          requestOptions: e.requestOptions,
          type: e.type,
          response: Response<dynamic>(requestOptions: e.requestOptions, statusCode: e.response?.statusCode)));
    }
    return JavaResponse.fromDio(e);
  }
}
