import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/sea_freight/sea_freight_models.dart';
import 'package:maleva/features/transaction/salesorder/add/sea_freight/container_sheet.dart';
import 'package:maleva/features/transaction/salesorder/add/sea_freight/sea_freight_cubit.dart';

/// The sale order's "Sea freight" card: shown only for sea freight import / export job types. Once FCL or LCL is
/// chosen, at least one container no. and the job's BL Copy (its own field on the form) are must; LCL also asks the
/// CBM. Saved with the job's SAVE.
class SeaFreightCard extends StatelessWidget {
  const SeaFreightCard({super.key, required this.isNewJob, required this.blNo, this.enabled = true});

  final bool isNewJob;

  /// The job's BL Copy field, only to say when it is still empty.
  final String blNo;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SeaFreightCubit, SeaFreightState>(
      builder: (context, state) {
        final mode = state.mode;
        if (mode == null) return const SizedBox.shrink();
        final cubit = context.read<SeaFreightCubit>();
        final draft = state.draft;
        final scheme = Theme.of(context).colorScheme;
        final missing = isNewJob && draft.freightLoad.isEmpty;
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: missing ? scheme.error : scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.directions_boat_outlined, color: scheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(mode == 'IMPORT' ? 'Sea freight import' : 'Sea freight export',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  if (missing) Text('Choose FCL or LCL', style: TextStyle(color: scheme.error, fontSize: 12)),
                ]),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    emptySelectionAllowed: true,
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: SeaFreightRules.fcl, label: Text('FCL · Full container')),
                      ButtonSegment(value: SeaFreightRules.lcl, label: Text('LCL · Shared')),
                    ],
                    selected: draft.freightLoad.isEmpty ? <String>{} : {draft.freightLoad},
                    onSelectionChanged: enabled
                        ? (picked) {
                            if (picked.isNotEmpty) cubit.setFreightLoad(picked.first);
                          }
                        : null,
                  ),
                ),
                if (draft.freightLoad.isNotEmpty && blNo.trim().isEmpty) ...[
                  const SizedBox(height: 6),
                  Text('BL Copy no. is must (type it in the BL Copy box)',
                      style: TextStyle(color: scheme.error, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
                if (draft.freightLoad == SeaFreightRules.lcl) ...[
                  const SizedBox(height: 8),
                  _TextBox(label: 'CBM (m³)', initial: draft.cbm, enabled: enabled, number: true, onChanged: cubit.setCbm),
                ],
                if (draft.freightLoad.isNotEmpty) _ContainerList(draft: draft, enabled: enabled),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TextBox extends StatefulWidget {
  const _TextBox({
    required this.label,
    required this.initial,
    required this.enabled,
    required this.onChanged,
    this.number = false,
  });

  final String label;
  final String initial;
  final bool enabled;
  final bool number;
  final ValueChanged<String> onChanged;

  @override
  State<_TextBox> createState() => _TextBoxState();
}

class _TextBoxState extends State<_TextBox> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _text,
        enabled: widget.enabled,
        keyboardType: widget.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        decoration: InputDecoration(labelText: widget.label, isDense: true, border: const OutlineInputBorder()),
        onChanged: widget.onChanged,
      );
}

class _ContainerList extends StatelessWidget {
  const _ContainerList({required this.draft, required this.enabled});

  final SeaFreightDraft draft;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SeaFreightCubit>();
    final scheme = Theme.of(context).colorScheme;
    Future<void> edit(int? index) async {
      final picked = await showContainerSheet(context,
          initial: index == null ? null : draft.containers[index],
          otherNumbers: {
            for (var i = 0; i < draft.containers.length; i++)
              if (i != index) SeaFreightRules.clean(draft.containers[i].containerNo),
          });
      if (picked != null) cubit.putContainer(index, picked);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < draft.containers.length; i++)
          Builder(builder: (context) {
            final c = draft.containers[i];
            final hint = SeaFreightRules.hint(c.containerNo);
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              onTap: enabled ? () => edit(i) : null,
              leading: CircleAvatar(radius: 12, child: Text('${i + 1}', style: const TextStyle(fontSize: 11))),
              title: Text(SeaFreightRules.clean(c.containerNo),
                  style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, letterSpacing: 0.5)),
              subtitle: Text(
                hint.error ?? hint.warning ?? (c.summary.isEmpty ? 'Tap to add size, type, seal' : c.summary),
                style: TextStyle(
                    color: hint.error != null ? scheme.error : (hint.warning != null ? Colors.orange.shade800 : null)),
              ),
              trailing: IconButton(
                tooltip: 'Remove container',
                icon: const Icon(Icons.delete_outline),
                onPressed: enabled ? () => cubit.removeContainer(i) : null,
              ),
            );
          }),
        Row(children: [
          TextButton.icon(
            onPressed: enabled ? () => edit(null) : null,
            icon: const Icon(Icons.add),
            label: const Text('Add container'),
          ),
          // the note takes the space left and wraps (it overflowed on a phone, owner 2026-12-05)
          Expanded(
            child: Text(
              draft.containers.isEmpty
                  ? 'No container yet — at least one is must'
                  : '${draft.containers.length} container${draft.containers.length == 1 ? '' : 's'}',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ]),
      ],
    );
  }
}
