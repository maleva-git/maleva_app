import 'package:flutter/material.dart';
import 'package:maleva/core/sea_freight/sea_freight_models.dart';
import 'package:maleva/core/theme/app_theme.dart';

/// Add or edit one container: number (must), size, type and seal (optional). Resolves to the container, or null when closed.
/// [otherNumbers] are the job's other containers (cleaned): the same number twice is refused.
Future<SeaContainer?> showContainerSheet(BuildContext context, {SeaContainer? initial, Set<String> otherNumbers = const {}}) =>
    showModalBottomSheet<SeaContainer>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: MalevaThemeScope(child: _ContainerForm(initial: initial, otherNumbers: otherNumbers)),
      ),
    );

class _ContainerForm extends StatefulWidget {
  const _ContainerForm({this.initial, required this.otherNumbers});

  final SeaContainer? initial;
  final Set<String> otherNumbers;

  @override
  State<_ContainerForm> createState() => _ContainerFormState();
}

class _ContainerFormState extends State<_ContainerForm> {
  late final _no = TextEditingController(text: widget.initial?.containerNo ?? '');
  late final _seal = TextEditingController(text: widget.initial?.sealNo ?? '');
  late int? _size = widget.initial?.size;
  late String? _type = widget.initial?.type;
  bool _tried = false;

  @override
  void dispose() {
    for (final c in [_no, _seal]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _noError {
    final clean = SeaFreightRules.clean(_no.text);
    final error = SeaFreightRules.hint(clean).error;
    if (error != null) return error;
    return widget.otherNumbers.contains(clean) ? 'Already on this job' : null;
  }

  void _done() {
    setState(() => _tried = true);
    if (_noError != null) return;
    Navigator.of(context).pop(SeaContainer(
      id: widget.initial?.id,
      containerNo: SeaFreightRules.clean(_no.text),
      size: _size,
      type: _type,
      sealNo: _seal.text.trim().isEmpty ? null : _seal.text.trim().toUpperCase(),
      // not asked on the screen (owner 2026-12-05); a value saved earlier is kept
      packages: widget.initial?.packages,
      weightKg: widget.initial?.weightKg,
      cbm: widget.initial?.cbm,
    ));
  }

  InputDecoration _box(String label, {String? error, String? helper}) =>
      InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder(), errorText: error, helperText: helper);

  @override
  Widget build(BuildContext context) {
    final warning = SeaFreightRules.hint(_no.text).warning;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.initial == null ? 'Add container' : 'Edit container',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: _no,
              autofocus: widget.initial == null,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700),
              decoration: _box('Container no. *', error: _tried || _no.text.length >= 11 ? _noError : null,
                  helper: warning ?? 'Like CSQU3054383'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: _size,
                  decoration: _box('Size (optional)'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('–')),
                    for (final s in SeaFreightRules.sizes) DropdownMenuItem<int?>(value: s, child: Text("$s'")),
                  ],
                  onChanged: (v) => setState(() => _size = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String?>(
                  initialValue: _type,
                  decoration: _box('Type (optional)'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('–')),
                    for (final e in SeaFreightRules.types.entries) DropdownMenuItem<String?>(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _type = v),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _seal, textCapitalization: TextCapitalization.characters, decoration: _box('Seal no. (optional)')),
            const SizedBox(height: 14),
            FilledButton(onPressed: _done, child: const Text('Done')),
          ],
        ),
      ),
    );
  }
}
