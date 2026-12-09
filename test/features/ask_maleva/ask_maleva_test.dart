import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/ask_maleva/ask_maleva_api.dart';
import 'package:maleva/features/ask_maleva/ask_maleva_models.dart';
import 'package:maleva/features/ask_maleva/ask_maleva_page.dart';
import 'package:maleva/features/mail_monitor/report/summary_speaker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/local_fonts.dart';

/// The Java answer, as it is sent.
Map<String, dynamic> javaAnswer({List<String> choices = const []}) => {
      'id': 9,
      'question': 'this month which customer give low job',
      'language': 'ta',
      'type': 'CUSTOMERS_LOW_THIS_PERIOD',
      'understood': 'I understood: customers giving fewer jobs than their normal, this month (1–10 Nov 2026).',
      'asOf': 'As of 10 Nov 2026',
      'text': '3 customers gave half of their normal or fewer.',
      'aiWorded': true,
      'note': null,
      'table': {
        'columns': ['Customer', 'Jobs'],
        'rows': [
          ['INCHCAPE', '0'],
        ],
      },
      'clarify': null,
      'choices': choices,
      'canAnswer': [],
    };

class _FakeApi extends AskMalevaApi {
  _FakeApi(this.answers) : super(Dio(), companyId: () => 6);

  final List<Map<String, dynamic>> answers;
  final asked = <String>[];
  final languages = <String?>[];

  @override
  Future<AskAnswer> askAssistant(String question,
      {String? language, CancelToken? cancelToken, void Function(AskLiveRun run)? onUpdate}) async {
    asked.add(question);
    languages.add(language);
    return AskAnswer.fromJava(answers[(asked.length - 1).clamp(0, answers.length - 1)]);
  }
}

/// The real [AskMalevaApi.askAssistant] over a stream and a JSON answer given by the test.
class _StreamApi extends AskMalevaApi {
  _StreamApi(this.events, {Duration wait = const Duration(milliseconds: 50)})
      : super(Dio(), companyId: () => 6, firstEventWait: wait);

  final Stream<AskEvent> Function() events;
  var jsonAsked = 0;

  @override
  Stream<AskEvent> assistantEvents(String question, {String? language, CancelToken? cancelToken}) => events();

  @override
  Future<AskAnswer> assistantJson(String question, {String? language, CancelToken? cancelToken}) async {
    jsonAsked++;
    return AskAnswer.fromJava(javaAnswer());
  }
}

AskEvent ev(Map<String, dynamic> m) => AskEvent.fromJson(m);

Map<String, dynamic> assistantAnswer() => {
      ...javaAnswer(),
      'type': 'ASSISTANT',
      'text': 'Wan Hai gave 12 jobs, 3 fewer than last month.',
      'mode': 'assistant',
      'steps': [
        {'label': 'Reading your question', 'tool': null, 'ok': true},
        {'label': 'How many jobs: Wan Hai, 1–17 Nov 2026', 'tool': 'countJobs', 'ok': true},
        {'label': 'Waiting for the AI (busy)', 'tool': null, 'ok': false},
      ],
    };

class _FakeSpeaker implements SummarySpeaker {
  final spoken = <String>[];

  @override
  Future<SpeakResult> speak(String text, {required String voice}) async {
    spoken.add('$voice|$text');
    return SpeakResult.spoken;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  setUpAll(installLocalTestFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'CEO'});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
  });

  test('reads the Java answer as it is', () {
    final a = AskAnswer.fromJava(javaAnswer());
    expect(a.id, 9);
    expect(a.language, 'ta');
    expect(a.table!.rows.single, ['INCHCAPE', '0']);
    expect(voiceFor(a.language), 'ta-IN');
    expect(voiceFor('ms'), 'ms-MY');
    expect(spokenText(a), '3 customers gave half of their normal or fewer.');
    expect(withChoice('Fuji owe how much', 'FUJI MARINE'), 'Fuji owe how much (customer: FUJI MARINE)');
  });

  group('SSE lines', () {
    Stream<List<int>> chunks(List<String> parts) => Stream.fromIterable([for (final p in parts) utf8.encode(p)]);

    test('an event split across chunks, and a multi-byte letter split in two', () async {
      final bytes = utf8.encode('data: {"type":"STEP_STARTED","stepName":"How many jobs: Wan Hai, 1–17 Nov"}\n\n');
      final cut = bytes.indexOf(0xE2) + 1; // inside the en dash
      final events = await sseEvents(Stream.fromIterable([bytes.sublist(0, 10), bytes.sublist(10, cut), bytes.sublist(cut)]))
          .toList();
      expect(events.single['stepName'], 'How many jobs: Wan Hai, 1–17 Nov');
    });

    test('several events in one chunk; other lines and broken data skipped; CRLF works', () async {
      final events = await sseEvents(chunks([
        ': keep-alive\n\nevent: x\ndata: {"type":"RUN_STARTED","runId":"r1"}\n\ndata: {"type":"STEP_STARTED","stepName":"A"}\r\n\r\n',
        'data: not json\n\ndata: {"type":"RUN_ERROR","message":"AI is busy"}',
      ])).toList();
      expect([for (final e in events) e['type']], ['RUN_STARTED', 'STEP_STARTED', 'RUN_ERROR']);
      expect(events.last['message'], 'AI is busy');
    });
  });

  test('reads mode and steps, and today\'s answer without them', () {
    final fast = AskAnswer.fromJava(javaAnswer());
    expect(fast.mode, 'fast');
    expect(fast.steps, isEmpty);
    expect(fast.isAssistant, isFalse);
    final a = AskAnswer.fromJava(assistantAnswer());
    expect(a.isAssistant, isTrue);
    expect([for (final s in a.steps) s.ok], [true, true, false]);
    expect(a.steps[1].tool, 'countJobs');
    expect(spokenText(a), 'Wan Hai gave 12 jobs, 3 fewer than last month.');
  });

  group('askAssistant', () {
    test('live steps, then the answer from RUN_FINISHED', () async {
      final api = _StreamApi(() => Stream.fromIterable([
            ev({'type': 'RUN_STARTED', 'threadId': 't', 'runId': 'r'}),
            ev({'type': 'STEP_STARTED', 'stepName': 'Reading your question'}),
            ev({'type': 'STEP_FINISHED', 'stepName': 'Reading your question', 'ok': true}),
            ev({'type': 'STEP_STARTED', 'stepName': 'Waiting for the AI (busy)'}),
            ev({'type': 'STEP_FINISHED', 'stepName': 'Waiting for the AI (busy)', 'ok': false}),
            ev({'type': 'TEXT_MESSAGE_START', 'messageId': 'm', 'role': 'assistant'}),
            ev({'type': 'TEXT_MESSAGE_CONTENT', 'messageId': 'm', 'delta': 'Wan Hai '}),
            ev({'type': 'TEXT_MESSAGE_CONTENT', 'messageId': 'm', 'delta': 'gave 12'}),
            ev({'type': 'RUN_FINISHED', 'threadId': 't', 'runId': 'r', 'result': assistantAnswer()}),
          ]));
      AskLiveRun? last;
      final a = await api.askAssistant('wan hai jobs', onUpdate: (r) => last = r);
      expect(a.type, 'ASSISTANT');
      expect(api.jsonAsked, 0);
      expect([for (final s in last!.steps) '${s.label}|${s.running}|${s.ok}'],
          ['Reading your question|false|true', 'Waiting for the AI (busy)|false|false']);
      expect(last!.text, 'Wan Hai gave 12');
    });

    test('RUN_ERROR is shown as the server\'s message', () async {
      final api = _StreamApi(() => Stream.fromIterable([ev({'type': 'RUN_ERROR', 'message': 'AI is busy'})]));
      await expectLater(api.askAssistant('q'), throwsA(isA<ApiFailure>().having((f) => f.message, 'message', 'AI is busy')));
    });

    test('no event within the wait: asks again as JSON', () async {
      final never = StreamController<AskEvent>();
      final api = _StreamApi(() => never.stream);
      final a = await api.askAssistant('q');
      expect(api.jsonAsked, 1);
      expect(a.text, '3 customers gave half of their normal or fewer.');
      await never.close();
    });

    test('stream fails to start: JSON; 403: the error, no JSON', () async {
      final broken = _StreamApi(() => Stream.error(const ApiFailure('Server error occurred. (502)', statusCode: 502)));
      expect((await broken.askAssistant('q')).id, 9);
      expect(broken.jsonAsked, 1);
      final denied = _StreamApi(() => Stream.error(const ApiFailure('Not allowed', statusCode: 403)));
      await expectLater(denied.askAssistant('q'), throwsA(isA<ApiFailure>()));
      expect(denied.jsonAsked, 0);
    });

    test('stream ends without RUN_FINISHED: JSON', () async {
      final api = _StreamApi(() => Stream.fromIterable([ev({'type': 'RUN_STARTED'})]));
      await api.askAssistant('q');
      expect(api.jsonAsked, 1);
    });

    test('Stop: AskStopped, no JSON', () async {
      final never = StreamController<AskEvent>();
      final api = _StreamApi(() => never.stream, wait: const Duration(seconds: 5));
      final cancel = CancelToken();
      final future = api.askAssistant('q', cancelToken: cancel);
      cancel.cancel();
      await expectLater(future, throwsA(isA<AskStopped>()));
      expect(api.jsonAsked, 0);
      await never.close();
    });
  });

  testWidgets('live steps with Stop; Stop says Stopped', (tester) async {
    final events = StreamController<AskEvent>();
    final api = _StreamApi(() => events.stream, wait: const Duration(seconds: 5));
    await tester.pumpWidget(MaterialApp(home: AskMalevaPage(api: api, speaker: _FakeSpeaker())));
    await tester.tap(find.text('Who is slowing down?'));
    await tester.pump();
    events.add(ev({'type': 'STEP_STARTED', 'stepName': 'Reading your question'}));
    await tester.pump();
    expect(find.text('Reading your question'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    await tester.tap(find.text('Stop'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Stopped'), findsOneWidget);
    expect(find.text('Stop'), findsNothing);
    expect(api.jsonAsked, 0);
    unawaited(events.close()); // awaiting it would wait outside the test's fake clock
  });

  testWidgets('assistant answer: How I worked it out folded; read aloud reads the answer only', (tester) async {
    final api = _FakeApi([assistantAnswer()]);
    final speaker = _FakeSpeaker();
    await tester.pumpWidget(MaterialApp(home: AskMalevaPage(api: api, speaker: speaker)));
    await tester.tap(find.text('Who is slowing down?'));
    await tester.pumpAndSettle();
    expect(find.text('How I worked it out'), findsOneWidget);
    expect(find.text('Reading your question'), findsNothing);
    await tester.tap(find.text('How I worked it out'));
    await tester.pumpAndSettle();
    expect(find.text('Reading your question'), findsOneWidget);
    await tester.tap(find.text('Read aloud'));
    await tester.pumpAndSettle();
    expect(speaker.spoken.single, 'ta-IN|Wan Hai gave 12 jobs, 3 fewer than last month.');
  });

  testWidgets('a fast answer shows no steps panel', (tester) async {
    await tester.pumpWidget(MaterialApp(home: AskMalevaPage(api: _FakeApi([javaAnswer()]), speaker: _FakeSpeaker())));
    await tester.tap(find.text('How many jobs this month?'));
    await tester.pumpAndSettle();
    expect(find.text('How I worked it out'), findsNothing);
    expect(find.text('Stop'), findsNothing);
  });

  testWidgets('asks a starter question and shows the understood line, the day, the words and the table', (tester) async {
    final api = _FakeApi([javaAnswer()]);
    final speaker = _FakeSpeaker();
    await tester.pumpWidget(MaterialApp(home: AskMalevaPage(api: api, speaker: speaker)));
    await tester.tap(find.text('This month which customer give low job?'));
    await tester.pumpAndSettle();
    expect(api.asked, ['This month which customer give low job?']);
    expect(api.languages, [null]);
    expect(find.textContaining('I understood: customers giving fewer jobs'), findsOneWidget);
    expect(find.text('As of 10 Nov 2026'), findsOneWidget);
    expect(find.text('INCHCAPE'), findsOneWidget);
    await tester.tap(find.text('Read aloud'));
    await tester.pumpAndSettle();
    expect(speaker.spoken.single, 'ta-IN|3 customers gave half of their normal or fewer.');
  });

  testWidgets('asks again with the customer picked', (tester) async {
    final api = _FakeApi([javaAnswer(choices: ['FUJI GLOBAL', 'FUJI MARINE']), javaAnswer()]);
    await tester.pumpWidget(MaterialApp(home: AskMalevaPage(api: api, speaker: _FakeSpeaker())));
    await tester.tap(find.text('Who owes us the most money?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('FUJI MARINE'));
    await tester.pumpAndSettle();
    expect(api.asked.last, 'Who owes us the most money? (customer: FUJI MARINE)');
  });
}
