import 'package:maleva/core/utils/json_read.dart';

/// Ask Maleva (change `ask-maleva`): the Java `AskMalevaService.Answer` read as it is.
class AskTable {
  const AskTable({this.columns = const [], this.rows = const []});

  factory AskTable.fromJava(dynamic v) {
    final m = JsonRead.map(v);
    final cols = m['columns'] is List ? [for (final c in m['columns'] as List) JsonRead.string(c)] : <String>[];
    final rows = m['rows'] is List
        ? [for (final r in m['rows'] as List) if (r is List) [for (final c in r) JsonRead.string(c)]]
        : <List<String>>[];
    return AskTable(columns: cols, rows: rows);
  }

  final List<String> columns;
  final List<List<String>> rows;
}

class AskTypeInfo {
  const AskTypeInfo(this.type, this.label, this.example);

  factory AskTypeInfo.fromJava(Map<String, dynamic> m) =>
      AskTypeInfo(JsonRead.string(m['type']), JsonRead.string(m['label']), JsonRead.string(m['example']));

  final String type;
  final String label;
  final String example;
}

/// One step of an assistant answer (change `ask-maleva-assistant`): the Java `Step {label, tool, ok}` as it is.
class AskStep {
  const AskStep({this.label = '', this.tool, this.ok = true});

  factory AskStep.fromJava(Map<String, dynamic> m) => AskStep(
        label: JsonRead.string(m['label']),
        tool: JsonRead.stringOrNull(m['tool']),
        ok: m['ok'] == null || JsonRead.boolean(m['ok']),
      );

  final String label;
  final String? tool;
  final bool ok;
}

class AskAnswer {
  const AskAnswer({
    this.id,
    this.question = '',
    this.language = 'en',
    this.type = 'UNKNOWN',
    this.understood,
    this.asOf,
    this.text = '',
    this.aiWorded = false,
    this.note,
    this.table,
    this.choices = const [],
    this.canAnswer = const [],
    this.mode = 'fast',
    this.steps = const [],
  });

  factory AskAnswer.fromJava(Map<String, dynamic> m) => AskAnswer(
        id: JsonRead.intOrNull(m['id']),
        question: JsonRead.string(m['question']),
        language: JsonRead.stringOrNull(m['language']) ?? 'en',
        type: JsonRead.stringOrNull(m['type']) ?? 'UNKNOWN',
        understood: JsonRead.stringOrNull(m['understood']),
        asOf: JsonRead.stringOrNull(m['asOf']),
        text: JsonRead.string(m['text']),
        aiWorded: JsonRead.boolean(m['aiWorded']),
        note: JsonRead.stringOrNull(m['note']),
        table: m['table'] == null ? null : AskTable.fromJava(m['table']),
        choices: m['choices'] is List ? [for (final c in m['choices'] as List) JsonRead.string(c)] : const [],
        canAnswer: [for (final t in JsonRead.listOfMaps(m['canAnswer'])) AskTypeInfo.fromJava(t)],
        mode: JsonRead.stringOrNull(m['mode']) ?? 'fast',
        steps: [for (final s in JsonRead.listOfMaps(m['steps'])) AskStep.fromJava(s)],
      );

  final int? id;
  final String question;
  final String language;
  final String type;
  final String? understood;
  final String? asOf;
  final String text;
  final bool aiWorded;
  final String? note;
  final AskTable? table;
  final List<String> choices;
  final List<AskTypeInfo> canAnswer;

  /// `fast` (one of the fixed question types, or the assistant switch off: today's answer) or `assistant`.
  final String mode;

  /// How the assistant worked it out; empty on the fast path.
  final List<AskStep> steps;

  /// An assistant answer: shows "How I worked it out" when it has steps.
  bool get isAssistant => mode == 'assistant' || type == 'ASSISTANT';
}

/// A step shown live while the assistant works: running until its `STEP_FINISHED` arrives.
class AskLiveStep {
  AskLiveStep(this.label);

  final String label;
  bool running = true;
  bool ok = true;
}

/// What has arrived so far on the stream: the steps and the answer words.
class AskLiveRun {
  final List<AskLiveStep> steps = [];
  final StringBuffer _text = StringBuffer();

  String get text => _text.toString();

  void startStep(String label) => steps.add(AskLiveStep(label));

  void finishStep(String label, {required bool ok}) {
    for (final s in steps.reversed) {
      if (s.running && s.label == label) {
        s
          ..running = false
          ..ok = ok;
        return;
      }
    }
    // a finish without its start: show it as done
    steps.add(AskLiveStep(label)
      ..running = false
      ..ok = ok);
  }

  void addText(String delta) => _text.write(delta);
}

/// The answer languages: null = the question's own language.
const askLanguages = <String?, String>{null: 'Same as question', 'en': 'English', 'ms': 'Bahasa Melayu', 'ta': 'தமிழ்'};

/// The phone's voice for reading aloud (Malaysia first).
String voiceFor(String language) => switch (language) {
      'ms' => 'ms-MY',
      'ta' => 'ta-IN',
      _ => 'en-MY',
    };

/// What is read aloud: the answer and its note.
String spokenText(AskAnswer a) => [a.text, if (a.note != null) a.note!].join('. ');

/// A choice asked again: the question with the customer picked.
String withChoice(String question, String choice) => '$question (customer: $choice)';
