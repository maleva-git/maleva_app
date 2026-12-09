import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/features/mail_monitor/report/summary_speaker.dart';

import 'ask_maleva_api.dart';
import 'ask_maleva_models.dart';

/// Ask Maleva (change `ask-maleva`, owner 2026-11-10): the CEO asks in English, Malay or Tamil and Maleva answers from
/// its own numbers. Voice: the keyboard's microphone (Gboard / iPhone keyboard) turns speech into text, so no audio is
/// sent; the answer can be read aloud with the phone's own voice. Read only.
///
/// Change `ask-maleva-assistant` (2026-11-17): the shared `POST /api/ask-maleva/assistant` stream shows the steps live,
/// then the answer; Stop cancels; "How I worked it out" (folded) under assistant answers. Fast answers look as before.
class AskMalevaPage extends StatefulWidget {
  const AskMalevaPage({super.key, this.api, this.speaker});

  /// For tests; the app uses the registered [AskMalevaApi] and the phone's voice.
  final AskMalevaApi? api;
  final SummarySpeaker? speaker;

  @override
  State<AskMalevaPage> createState() => _AskMalevaPageState();
}

class _Turn {
  _Turn(this.question);

  final String question;
  AskAnswer? answer;
  String? error;
  AskLiveRun? live;
  CancelToken? cancel;
  bool stopped = false;
}

class _AskMalevaPageState extends State<AskMalevaPage> {
  late final AskMalevaApi _api = widget.api ?? sl<AskMalevaApi>();
  late final SummarySpeaker _speaker = widget.speaker ?? TtsSummarySpeaker();
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final List<_Turn> _turns = [];
  String? _language;
  bool _busy = false;
  _Turn? _running;

  static const _starters = [
    'How many jobs this month?',
    'This month which customer give low job?',
    'Who owes us the most money?',
    'Who is slowing down?',
    'இந்த மாசம் எத்தனை job?',
    'Bulan ni berapa job?',
  ];

  @override
  void dispose() {
    _speaker.stop();
    for (final t in _turns) {
      t.cancel?.cancel();
    }
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String question) async {
    final q = question.trim();
    if (q.isEmpty || _busy) return;
    final turn = _Turn(q);
    setState(() {
      _turns.add(turn);
      _running = turn;
      _busy = true;
      _text.clear();
    });
    final cancel = turn.cancel = CancelToken();
    try {
      final answer = await _api.askAssistant(q, language: _language, cancelToken: cancel, onUpdate: (run) {
        if (mounted && !turn.stopped) setState(() => turn.live = run);
      });
      if (!turn.stopped) turn.answer = answer;
    } on AskStopped {
      turn.stopped = true;
    } catch (e) {
      if (!turn.stopped) turn.error = '$e';
    }
    turn.cancel = null;
    if (!mounted) return;
    setState(() {
      // a stopped turn already freed the input; a newer question may be running now
      if (identical(_running, turn)) {
        _running = null;
        _busy = false;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _stop(_Turn turn) {
    if (turn.cancel == null || turn.stopped) return;
    setState(() {
      turn.stopped = true;
      if (identical(_running, turn)) {
        _running = null;
        _busy = false;
      }
    });
    turn.cancel!.cancel('Stopped');
  }

  Future<void> _readAloud(AskAnswer a) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await _speaker.speak(spokenText(a), voice: voiceFor(a.language));
    if (result == SpeakResult.noVoice) {
      messenger.showSnackBar(SnackBar(
          content: Text('This phone has no ${askLanguages[a.language] ?? 'English'} voice. '
              'Add it in the phone settings (Text-to-speech).')));
    } else if (result == SpeakResult.failed || result == SpeakResult.needsRebuild) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not read aloud.')));
    }
  }

  Future<void> _markWrong(AskAnswer a) async {
    if (a.id == null) return;
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('What was wrong?'),
        content: TextField(
            controller: controller, decoration: const InputDecoration(hintText: 'e.g. wrong customer, wrong month')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, controller.text), child: const Text('Send')),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      messenger.showSnackBar(SnackBar(content: Text(await _api.markWrong(a.id!, note))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Px.page,
        appBar: CustomGradientAppBar(
          title: 'Ask Maleva',
          isTablet: MediaQuery.sizeOf(context).width >= 600,
          showBackButton: true,
        ),
        body: Column(children: [
          Expanded(child: _turns.isEmpty ? _welcome() : _chat()),
          _inputBar(),
        ]),
      );

  Widget _welcome() => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Ask in English, Bahasa Melayu or தமிழ். Type, or tap the microphone on your keyboard and speak.',
            textAlign: TextAlign.center, style: TextStyle(color: Px.sub)),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          for (final s in _starters) ActionChip(label: Text(s), onPressed: () => _send(s)),
        ]),
      ]);

  Widget _chat() => ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        itemCount: _turns.length,
        itemBuilder: (context, i) {
          final t = _turns[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0xFF7C3AED), borderRadius: BorderRadius.circular(14)),
                  child: Text(t.question, style: const TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(height: 6),
              if (t.answer != null)
                _AnswerCard(
                  answer: t.answer!,
                  onChoice: (c) => _send(withChoice(t.question, c)),
                  onExample: _send,
                  onSpeak: () => _readAloud(t.answer!),
                  onWrong: () => _markWrong(t.answer!),
                )
              else if (t.error != null)
                Text(t.error!, style: const TextStyle(color: Px.red))
              else
                _WorkingCard(live: t.live, stopped: t.stopped, onStop: t.stopped ? null : () => _stop(t)),
            ]),
          );
        },
      );

  Widget _inputBar() => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          decoration: const BoxDecoration(color: Px.card, border: Border(top: BorderSide(color: Px.line))),
          child: Row(children: [
            PopupMenuButton<String?>(
              tooltip: 'Answer language',
              initialValue: _language,
              onSelected: (v) => setState(() => _language = v),
              itemBuilder: (_) =>
                  [for (final e in askLanguages.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(_language == null ? 'Auto' : _language!.toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: Px.brand)),
              ),
            ),
            Expanded(
              child: TextField(
                controller: _text,
                maxLength: 500,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: _send,
                decoration: const InputDecoration(
                  hintText: 'Type, or use the keyboard mic',
                  counterText: '',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Ask',
              onPressed: _busy ? null : () => _send(_text.text),
              icon: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_rounded, color: Color(0xFF7C3AED)),
            ),
          ]),
        ),
      );
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard(
      {required this.answer,
      required this.onChoice,
      required this.onExample,
      required this.onSpeak,
      required this.onWrong});

  final AskAnswer answer;
  final ValueChanged<String> onChoice;
  final ValueChanged<String> onExample;
  final VoidCallback onSpeak;
  final VoidCallback onWrong;

  @override
  Widget build(BuildContext context) {
    final a = answer;
    final table = a.table;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration:
          BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: Px.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (a.understood != null)
          Text(a.understood!,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6D28D9))),
        if (a.asOf != null) Text(a.asOf!, style: const TextStyle(fontSize: 11, color: Px.muted)),
        const SizedBox(height: 4),
        Text(a.text, style: const TextStyle(color: Px.ink, height: 1.35)),
        if (a.note != null) Text(a.note!, style: const TextStyle(fontSize: 12, color: Px.amber)),
        if (a.choices.isNotEmpty)
          Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final c in a.choices) ActionChip(label: Text(c), onPressed: () => onChoice(c))]),
        for (final t in a.canAnswer)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(t.label, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(t.example),
            onTap: () => onExample(t.example.split(' / ').first),
          ),
        if (table != null && table.rows.isNotEmpty) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 30,
              dataRowMinHeight: 28,
              dataRowMaxHeight: 40,
              columnSpacing: 14,
              columns: [
                for (final c in table.columns) DataColumn(label: Text(c, style: const TextStyle(fontSize: 11)))
              ],
              rows: [
                for (final r in table.rows.take(30))
                  DataRow(cells: [
                    for (var k = 0; k < table.columns.length; k++)
                      DataCell(Text(k < r.length ? r[k] : '', style: const TextStyle(fontSize: 12))),
                  ]),
              ],
            ),
          ),
          if (table.rows.length > 30)
            Text('+ ${table.rows.length - 30} more (see the web page)',
                style: const TextStyle(fontSize: 11, color: Px.muted)),
        ],
        if (a.isAssistant && a.steps.isNotEmpty)
          Material(
              type: MaterialType.transparency,
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 4),
                  dense: true,
                  title: const Text('How I worked it out',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Px.sub)),
                  children: [for (final s in a.steps) _StepLine(label: s.label, running: false, ok: s.ok)],
                ),
              )),
        const SizedBox(height: 4),
        Row(children: [
          TextButton.icon(
              onPressed: onSpeak, icon: const Icon(Icons.volume_up_rounded, size: 18), label: const Text('Read aloud')),
          if (a.id != null)
            TextButton.icon(
                onPressed: onWrong, icon: const Icon(Icons.flag_outlined, size: 18), label: const Text('Wrong')),
        ]),
      ]),
    );
  }
}

/// While the assistant works: the steps as they arrive, the words so far, and Stop. Says "Stopped" after Stop.
class _WorkingCard extends StatelessWidget {
  const _WorkingCard({required this.live, required this.stopped, required this.onStop});

  final AskLiveRun? live;
  final bool stopped;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    final steps = live?.steps ?? const <AskLiveStep>[];
    final text = live?.text ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
      decoration:
          BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: Px.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (steps.isEmpty && !stopped) const Text('Maleva is looking…', style: TextStyle(color: Px.muted)),
        for (final s in steps) _StepLine(label: s.label, running: s.running && !stopped, ok: s.ok),
        if (text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 8),
            child: Text(text, style: const TextStyle(color: Px.ink, height: 1.35)),
          ),
        Row(children: [
          if (stopped)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('Stopped', style: TextStyle(fontWeight: FontWeight.w600, color: Px.sub)),
            )
          else
            TextButton.icon(
                onPressed: onStop, icon: const Icon(Icons.stop_circle_outlined, size: 18), label: const Text('Stop')),
        ]),
      ]),
    );
  }
}

/// One step: a spinner while it runs, a check when done, a muted cross when it did not work.
class _StepLine extends StatelessWidget {
  const _StepLine({required this.label, required this.running, required this.ok});

  final String label;
  final bool running;
  final bool ok;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 18,
            height: 18,
            child: running
                ? const Padding(padding: EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 16, color: ok ? Px.green : Px.muted),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: ok ? Px.sub : Px.muted))),
        ]),
      );
}
