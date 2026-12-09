import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../../core/network/api_failure.dart';
import '../../../../core/rti/rti_api.dart';

/// fw2 (owner 2026-11-02): the customs seal no on the stop card. At a seal stop the agent types the seal no he puts on
/// the truck; at a break seal stop he sees the seal no typed at the seal and taps "Matches", or "Different" and types
/// what he sees — the proof the seal was not touched on the way.
Future<void> showSealNoSheet(BuildContext context, {required int stopId, required String title}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SealNoSheet(stopId: stopId, title: title),
    ),
  );
}

class SealNoSheet extends StatefulWidget {
  const SealNoSheet({super.key, required this.stopId, required this.title, this.api});

  final int stopId;
  final String title;
  final RtiApi? api;

  @override
  State<SealNoSheet> createState() => _SealNoSheetState();
}

class _SealNoSheetState extends State<SealNoSheet> {
  late final RtiApi _api = widget.api ?? GetIt.instance<RtiApi>();
  final TextEditingController _box = TextEditingController();
  StopSeal? _seal;
  String? _error;
  bool _saving = false;
  bool _different = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _box.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final seal = await _api.stopSeal(widget.stopId);
      if (!mounted) return;
      setState(() {
        _seal = seal;
        _error = null;
        _different = seal.isBreak && seal.matches == false;
        _box.text = seal.isBreak && seal.matches != false ? '' : (seal.sealNo ?? '');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ApiFailure ? e.message : 'Could not load the seal no');
    }
  }

  Future<void> _run(Future<StopSeal> Function() work, String done) async {
    setState(() => _saving = true);
    try {
      final seal = await work();
      if (!mounted) return;
      setState(() => _seal = seal);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiFailure ? e.message : 'Could not save')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _saveSeal() {
    if (_box.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Type the seal no')));
      return;
    }
    _run(() => _api.saveStopSeal(widget.stopId, _box.text), 'Seal no saved');
  }

  void _check(bool matches) {
    if (!matches && _box.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Type the seal no you see')));
      return;
    }
    _run(() => _api.checkStopSeal(widget.stopId, matches: matches, seen: matches ? null : _box.text),
        matches ? 'Seal checked: matches' : 'Seal check saved: different');
  }

  @override
  Widget build(BuildContext context) {
    final seal = _seal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Seal no · ${widget.title}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
          if (seal == null && _error == null) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
          if (seal != null && !seal.isBreak) ..._sealStop(seal),
          if (seal != null && seal.isBreak) ..._breakStop(seal),
        ],
      ),
    );
  }

  List<Widget> _sealStop(StopSeal seal) => [
        const Text('Type the customs seal no you put on the truck.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _box,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Seal no', isDense: true, border: OutlineInputBorder()),
                onSubmitted: (_) => _saveSeal(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _saving ? null : _saveSeal, child: const Text('Save')),
          ],
        ),
      ];

  List<Widget> _breakStop(StopSeal seal) => [
        Text(
          seal.expected.isEmpty
              ? 'No seal no typed at the seal yet. Check the seal on the truck.'
              : 'Seal no on the truck should be: ${seal.expected.join(', ')}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (seal.matches != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(seal.matches! ? 'You answered: matches' : 'You answered: different (${seal.sealNo ?? ''})',
                style: TextStyle(fontSize: 12, color: seal.matches! ? Colors.green : Colors.red)),
          ),
        const SizedBox(height: 10),
        if (!_different)
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _saving || seal.expected.isEmpty ? null : () => _check(true),
                  icon: const Icon(Icons.check),
                  label: const Text('Matches'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => setState(() => _different = true),
                  child: const Text('Different'),
                ),
              ),
            ],
          ),
        if (_different)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _box,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(labelText: 'Seal no you see', isDense: true, border: OutlineInputBorder()),
                  onSubmitted: (_) => _check(false),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _saving ? null : () => _check(false), child: const Text('Save')),
            ],
          ),
      ];
}
