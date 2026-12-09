import 'dart:io';

import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/theme/status_tone.dart';
import 'package:maleva/core/zb_paper/zb_paper_api.dart';
import 'package:maleva/core/zb_paper/zb_paper_form.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

/// Opens PDF bytes on the phone (tests give their own).
typedef ZbPdfOpener = Future<void> Function(List<int> bytes, String name);

Future<void> _openPdf(List<int> bytes, String name) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes);
  final result = await OpenFile.open(file.path);
  if (result.type != ResultType.done) throw Exception(result.message);
}

/// The ZB paper of a saved job (change `zb-paper-in-app`, the web's ZB paper window): what is missing, what the
/// paper takes from the job, the typed fields with Save, and Print once nothing is missing and all is saved.
Future<void> showZbPaperSheet(BuildContext context, {required int saleOrderId, required String jobNo}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => Theme(data: AppTheme.light(), child: ZbPaperSheet(saleOrderId: saleOrderId, jobNo: jobNo)),
    );

class ZbPaperSheet extends StatefulWidget {
  const ZbPaperSheet({super.key, required this.saleOrderId, required this.jobNo, this.api, this.openPdf});

  final int saleOrderId;
  final String jobNo;

  /// For tests; the app uses the registered [ZbPaperApi].
  final ZbPaperApi? api;
  final ZbPdfOpener? openPdf;

  @override
  State<ZbPaperSheet> createState() => _ZbPaperSheetState();
}

class _ZbPaperSheetState extends State<ZbPaperSheet> {
  late final ZbPaperApi _api = widget.api ?? sl<ZbPaperApi>();

  // consignor name, consignor address, packages, weight, declared value, currency, rate, description
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _packages = TextEditingController();
  final _weight = TextEditingController();
  final _value = TextEditingController();
  final _currency = TextEditingController();
  final _rate = TextEditingController();
  final _description = TextEditingController();

  ZbPaperCheck? _check;
  ZbPaperForm _saved = const ZbPaperForm();
  String? _loadError;
  String? _note;
  bool _noteIsError = false;
  bool _saving = false;
  bool _printing = false;

  List<TextEditingController> get _all => [_name, _address, _packages, _weight, _value, _currency, _rate, _description];

  @override
  void initState() {
    super.initState();
    for (final c in _all) {
      c.addListener(_typed);
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  void _typed() {
    if (mounted) setState(() {});
  }

  ZbPaperForm get _form => ZbPaperForm(
        consignorName: _name.text,
        consignorAddress: _address.text,
        packages: _packages.text,
        weightKg: _weight.text,
        declaredValue: _value.text,
        declaredCurrency: _currency.text,
        declaredRate: _rate.text,
        description: _description.text,
      );

  /// Shows a check answer: the typed fields become what the job has saved.
  void _show(ZbPaperCheck check) {
    final form = ZbPaperForm.of(check.fields);
    _check = check;
    _saved = form;
    _name.text = form.consignorName;
    _address.text = form.consignorAddress;
    _packages.text = form.packages;
    _weight.text = form.weightKg;
    _value.text = form.declaredValue;
    _currency.text = form.declaredCurrency;
    _rate.text = form.declaredRate;
    _description.text = form.description;
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _check = null;
    });
    try {
      final check = await _api.check(widget.saleOrderId);
      if (!mounted) return;
      setState(() => _show(check));
    } catch (e) {
      if (mounted) setState(() => _loadError = e.toString());
    }
  }

  void _say(String text, {bool error = false}) => setState(() {
        _note = text;
        _noteIsError = error;
      });

  Future<void> _save() async {
    final problem = validateZbPaperForm(_form);
    if (problem != null) return _say(problem, error: true);
    setState(() {
      _saving = true;
      _note = null;
    });
    try {
      final check = await _api.saveFields(
          widget.saleOrderId, toZbPaperBody(_form, withQuantity: _check?.quantitySupported ?? false));
      if (!mounted) return;
      setState(() {
        _show(check);
        _note = 'ZB paper fields saved';
        _noteIsError = false;
      });
    } catch (e) {
      if (mounted) _say(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _print() async {
    setState(() {
      _printing = true;
      _note = null;
    });
    try {
      final bytes = await _api.pdf(widget.saleOrderId);
      final name = 'ZB-paper-${widget.jobNo.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '')}.pdf';
      await (widget.openPdf ?? _openPdf)(bytes, name);
    } catch (e) {
      if (mounted) _say(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mc = context.mc;
    final check = _check;
    final dirty = check != null && _form.differsFrom(_saved);
    final blocked = check == null ? null : zbPrintBlockReason(check, dirty: dirty);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
          child: Row(children: [
            const Icon(Icons.description_outlined, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text('ZB paper · ${widget.jobNo}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded), tooltip: 'Close'),
          ]),
        ),
        if (check == null && _loadError == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (check == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            child: Column(children: [
              Text(_loadError ?? 'Could not check the job.',
                  textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: mc.toneFg(StatusTone.danger))),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                  onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Try again')),
            ]),
          )
        else ...[
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Checklist(missing: check.missing, warnings: check.warnings),
                const SizedBox(height: 12),
                _Facts(fields: check.fields),
                const SizedBox(height: 16),
                _field('Consignor name', _name, hint: 'MASTER OF <vessel>'),
                _field('Consignor address', _address, hint: "From the customer's CIPL or mail", lines: 3),
                if (check.quantitySupported)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 3, child: _field('Total packages', _packages, hint: 'e.g. 1 PKG')),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: _field('Weight (kg)', _weight, hint: 'e.g. 7.5', number: true)),
                  ]),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: _field('Declared value', _value, number: true)),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: _field('Currency', _currency, hint: 'RM')),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: _field('Rate to RM', _rate, hint: '1', number: true)),
                ]),
                _field('Description', _description),
              ]),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: mc.outline))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (_note != null || blocked != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_note ?? blocked!,
                          key: const Key('zb-paper-note'),
                          style: text.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: _note == null
                                  ? mc.muted
                                  : mc.toneFg(_noteIsError ? StatusTone.danger : StatusTone.success))),
                    ),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: !dirty || _saving ? null : _save,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: Text(_saving ? 'Saving...' : 'Save fields'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: blocked != null || _printing ? null : _print,
                        icon: const Icon(Icons.print_outlined, size: 18),
                        label: Text(_printing ? 'Opening...' : 'Print ZB paper'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _field(String label, TextEditingController controller, {String? hint, int lines = 1, bool number = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          minLines: lines,
          maxLines: lines,
          keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
          textCapitalization: number ? TextCapitalization.none : TextCapitalization.characters,
          decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), isDense: true),
        ),
      );
}

/// What stops the print (red) and what to look at (amber); green when nothing is missing.
class _Checklist extends StatelessWidget {
  const _Checklist({required this.missing, required this.warnings});

  final List<String> missing;
  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    Widget box(StatusTone tone, IconData icon, String? title, List<String> lines) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null)
              Padding(
                padding: EdgeInsets.only(bottom: lines.isEmpty ? 0 : 4),
                child: Row(children: [
                  if (lines.isEmpty) ...[Icon(icon, size: 16, color: mc.toneFg(tone)), const SizedBox(width: 6)],
                  Expanded(
                    child: Text(title,
                        style: text.bodySmall?.copyWith(color: mc.toneFg(tone), fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 14, color: mc.toneFg(tone))),
                  const SizedBox(width: 6),
                  Expanded(child: Text(line, style: text.bodySmall?.copyWith(color: mc.toneFg(tone)))),
                ]),
              ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (missing.isNotEmpty)
        box(StatusTone.danger, Icons.cancel_outlined, 'Missing - the paper cannot print yet', missing)
      else
        box(StatusTone.success, Icons.check_circle_outline_rounded, 'Nothing missing', const []),
      if (warnings.isNotEmpty) box(StatusTone.warning, Icons.warning_amber_rounded, null, warnings),
    ]);
  }
}

/// What the paper takes from the job as it is (not typed here), and Maleva's address for the job's port.
class _Facts extends StatelessWidget {
  const _Facts({required this.fields});

  final ZbPaperFields fields;

  static String _dmy(String iso) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(iso);
    return m == null ? '-' : '${m[3]}/${m[2]}/${m[1]}';
  }

  static String _num(double? value) => value == null ? '-' : value.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 104, child: Text(label, style: text.bodySmall?.copyWith(color: mc.muted))),
            Expanded(child: Text(value, style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      fact('Invoice no', fields.invoiceNo.isEmpty ? '-' : fields.invoiceNo),
      fact('Date', _dmy(fields.date)),
      fact('Packages', fields.packages.trim().isEmpty ? '-' : fields.packages.trim()),
      fact('Weight (kg)', _num(fields.weightKg)),
      fact('Value (RM)', _num(fields.valueRm)),
      const SizedBox(height: 8),
      Text("Maleva address (by the job's port)", style: text.bodySmall?.copyWith(color: mc.muted)),
      const SizedBox(height: 2),
      if (fields.malevaAddress.isEmpty)
        Text('-', style: text.bodySmall?.copyWith(color: mc.faint))
      else
        for (final line in fields.malevaAddress) Text(line, style: text.bodySmall),
      if (fields.portLabel.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(fields.portLabel,
              key: const Key('zb-paper-port'), style: text.bodySmall?.copyWith(fontWeight: FontWeight.w800)),
        ),
    ]);
  }
}
