import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maleva/core/charges_check/charges_hint_api.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/theme/app_typography.dart';

// Adding or changing an item line on the sale order (owner 2026-12-05: "make it easy to add and remove, like the
// web"). The product is picked first (search sheet); this card then opens with the product's sale rate already
// filled, the customer's quoted and usual rates as one-tap chips (the web's rate suggestions, the shared
// POST /api/charges-check/rates), quantity with - and + buttons, and the amount worked out live. Nothing is saved
// until "Save"; "Add & next" saves and picks the next product. The pricing is the form's: qty x rate, plus GST %.

/// One item line being typed.
class ItemDraft {
  const ItemDraft({
    required this.productId,
    required this.code,
    required this.name,
    this.qty = 1,
    this.rate = 0,
    this.gst = 0,
  });

  final int productId;
  final String code;
  final String name;
  final double qty;
  final double rate;
  final double gst;
}

/// What the sheet ended with.
sealed class ItemChoice {
  const ItemChoice();
}

/// Save the line; [next] asks for another product straight after.
class ItemSave extends ItemChoice {
  const ItemSave(this.draft, {this.next = false});
  final ItemDraft draft;
  final bool next;
}

class ItemRemove extends ItemChoice {
  const ItemRemove();
}

/// Change the product (the form opens the product search and comes back here).
class ItemChangeProduct extends ItemChoice {
  const ItemChangeProduct(this.draft);
  final ItemDraft draft;
}

/// The line's amount, as the form prices it: qty x rate, plus GST % when given.
double itemAmount(double qty, double rate, double gst) {
  final net = qty * rate;
  return gst != 0 ? net + net * gst / 100 : net;
}

String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
String _money(double v) => v.toStringAsFixed(2);

/// Opens the item card for [draft]. [isNew]: a line being added (shows "Add & next"; no Remove). [loadRates] gives the
/// customer's usual / quoted rates for the product (null: not asked, e.g. no customer chosen yet).
Future<ItemChoice?> showItemSheet(
  BuildContext context,
  ItemDraft draft, {
  required bool isNew,
  Future<List<ItemRates>> Function()? loadRates,
  ValueChanged<ItemRates>? onRatesShown,
  void Function(int itemId, int choice)? onRateChosen,
}) {
  return showModalBottomSheet<ItemChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ItemSheet(
        draft: draft, isNew: isNew, loadRates: loadRates, onRatesShown: onRatesShown, onRateChosen: onRateChosen),
  );
}

class ItemSheet extends StatefulWidget {
  const ItemSheet(
      {super.key, required this.draft, required this.isNew, this.loadRates, this.onRatesShown, this.onRateChosen});

  final ItemDraft draft;
  final bool isNew;
  final Future<List<ItemRates>> Function()? loadRates;

  /// The rates shown for this product (for the rate log sent after the save).
  final ValueChanged<ItemRates>? onRatesShown;

  /// A rate chip tapped: 1-3 = which suggestion, 4 = the quoted price.
  final void Function(int itemId, int choice)? onRateChosen;

  @override
  State<ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<ItemSheet> {
  late final _qty = TextEditingController(text: _num(widget.draft.qty));
  late final _rate = TextEditingController(text: widget.draft.rate > 0 ? _money(widget.draft.rate) : '');
  late final _gst = TextEditingController(text: widget.draft.gst != 0 ? _num(widget.draft.gst) : '');
  ItemRates? _rates;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final load = widget.loadRates;
    if (load != null) {
      _loading = true;
      load().then((all) {
        if (!mounted) return;
        setState(() {
          _rates = all.where((r) => r.itemId == widget.draft.productId).firstOrNull;
          _loading = false;
        });
        if (_rates != null) widget.onRatesShown?.call(_rates!);
      }).catchError((Object e) {
        // the suggestions never stop the line: a failure only leaves them off
        debugPrint('item rates: $e');
        if (mounted) setState(() => _loading = false);
      });
    }
  }

  @override
  void dispose() {
    _qty.dispose();
    _rate.dispose();
    _gst.dispose();
    super.dispose();
  }

  double get qty => double.tryParse(_qty.text.trim()) ?? 0;
  double get rate => double.tryParse(_rate.text.trim()) ?? 0;
  double get gst => double.tryParse(_gst.text.trim()) ?? 0;

  ItemDraft get _draft => ItemDraft(
      productId: widget.draft.productId, code: widget.draft.code, name: widget.draft.name, qty: qty, rate: rate, gst: gst);

  void _setQty(double v) => setState(() => _qty.text = _num(v < 0 ? 0 : v));
  void _setRate(double v) => setState(() => _rate.text = _money(v));

  @override
  Widget build(BuildContext context) {
    final amount = itemAmount(qty, rate, gst);
    final canSave = qty > 0;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Center(
              child: Container(
                  width: 40, height: 4, decoration: BoxDecoration(color: colour.border, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 12),
            // ── the product ──
            Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(color: colour.brandLight, shape: BoxShape.circle),
                child: const Icon(Icons.inventory_2_outlined, color: colour.brand, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.draft.name,
                      key: const Key('item-name'),
                      style: AppTypography.bodyLarge(color: colour.brandDark, fontWeight: FontWeight.bold)),
                  if (widget.draft.code.trim().isNotEmpty)
                    Text(widget.draft.code, style: AppTypography.bodySmall(color: colour.textSub)),
                ]),
              ),
              TextButton(
                key: const Key('item-change'),
                style: TextButton.styleFrom(foregroundColor: colour.brand),
                onPressed: () => Navigator.pop(context, ItemChangeProduct(_draft)),
                child: const Text('Change'),
              ),
            ]),
            const SizedBox(height: 14),
            // ── quantity and rate ──
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 5,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _label('Quantity'),
                  Row(children: [
                    _stepButton(Icons.remove_rounded, 'item-minus', qty > 1 ? () => _setQty(qty - 1) : null),
                    Expanded(
                      child: TextField(
                        key: const Key('item-qty'),
                        controller: _qty,
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                        onChanged: (_) => setState(() {}),
                        style: AppTypography.heading2(color: colour.textMain),
                        decoration: _box(),
                      ),
                    ),
                    _stepButton(Icons.add_rounded, 'item-plus', () => _setQty(qty + 1)),
                  ]),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _label('Rate'),
                  TextField(
                    key: const Key('item-rate'),
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    onChanged: (_) => setState(() {}),
                    style: AppTypography.heading2(color: colour.textMain),
                    decoration: _box(hint: '0.00'),
                  ),
                ]),
              ),
            ]),
            // ── the customer's quoted / usual rates, one tap to use ──
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (_rates != null) _suggestions(_rates!),
            const SizedBox(height: 12),
            // ── GST ──
            Row(children: [
              _label('GST %'),
              const SizedBox(width: 12),
              SizedBox(
                width: 90,
                child: TextField(
                  key: const Key('item-gst'),
                  controller: _gst,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                  onChanged: (_) => setState(() {}),
                  decoration: _box(hint: '0'),
                ),
              ),
              const Spacer(),
            ]),
            const SizedBox(height: 14),
            // ── the amount, worked out as you type ──
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: colour.brandLight, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Amount', style: AppTypography.bodySmall(color: colour.textSub)),
                    Text('${_num(qty)} × ${_money(rate)}${gst != 0 ? ' + GST ${_num(gst)}%' : ''}',
                        style: AppTypography.bodySmall(color: colour.textSub)),
                  ]),
                ),
                Text(_money(amount),
                    key: const Key('item-amount'), style: AppTypography.heading1(color: colour.brandDark)),
              ]),
            ),
            if (rate <= 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: Colors.orange.shade800),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('No rate yet. Type it, or leave it and the review will remind you.',
                        style: AppTypography.bodySmall(color: Colors.orange.shade800)),
                  ),
                ]),
              ),
            const SizedBox(height: 16),
            // ── buttons ──
            Row(children: [
              if (!widget.isNew)
                IconButton.outlined(
                  key: const Key('item-remove'),
                  tooltip: 'Remove this item',
                  style: IconButton.styleFrom(
                      foregroundColor: colour.red, side: BorderSide(color: colour.red.withValues(alpha: 0.4))),
                  onPressed: () => Navigator.pop(context, const ItemRemove()),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              if (widget.isNew)
                Expanded(
                  child: OutlinedButton(
                    key: const Key('item-next'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: colour.brand,
                        side: BorderSide(color: colour.brand.withValues(alpha: 0.5)),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: canSave ? () => Navigator.pop(context, ItemSave(_draft, next: true)) : null,
                    child: const Text('Add & next'),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('item-save'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: colour.brand,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: canSave ? () => Navigator.pop(context, ItemSave(_draft)) : null,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(widget.isNew ? 'Add item' : 'Save'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _suggestions(ItemRates r) {
    if (r.receipt) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text('This charge is billed as per receipt: type the receipt amount.',
            style: AppTypography.bodySmall(color: colour.textSub)),
      );
    }
    final chips = <Widget>[
      if (r.quoted != null)
        _rateChip('Quoted ${_money(r.quoted!.rate)}',
            r.quoted!.quotationNo.isEmpty ? 'quotation' : r.quoted!.quotationNo, r.quoted!.rate, 4, quoted: true),
      for (final (i, s) in r.rates.indexed)
        _rateChip(_money(s.rate), '${s.uses} job${s.uses == 1 ? '' : 's'}${s.jobNo.isEmpty ? '' : ' · ${s.jobNo}'}', s.rate,
            i + 1),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.label.isEmpty ? "This customer's rates" : r.label,
            style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ]),
    );
  }

  Widget _rateChip(String title, String sub, double value, int choice, {bool quoted = false}) {
    final on = (rate - value).abs() < 0.005;
    return InkWell(
      key: Key('item-rate-${_money(value)}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        _setRate(value);
        widget.onRateChosen?.call(widget.draft.productId, choice);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: on ? colour.brand : (quoted ? colour.green.withValues(alpha: 0.08) : Colors.white),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? colour.brand : (quoted ? colour.green.withValues(alpha: 0.5) : colour.border)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title,
              style: AppTypography.bodyLarge(
                  color: on ? Colors.white : (quoted ? colour.green : colour.textMain), fontWeight: FontWeight.bold)),
          Text(sub, style: AppTypography.bodySmall(color: on ? Colors.white : colour.textSub).copyWith(fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t, style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontWeight: FontWeight.w600)),
      );

  Widget _stepButton(IconData icon, String key, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: IconButton.filledTonal(
          key: Key(key),
          onPressed: onTap,
          style: IconButton.styleFrom(
              backgroundColor: colour.brandLight, foregroundColor: colour.brand, minimumSize: const Size(44, 48)),
          icon: Icon(icon),
        ),
      );

  InputDecoration _box({String? hint}) => InputDecoration(
        hintText: hint,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
        filled: true,
        fillColor: Colors.white,
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: colour.border)),
        focusedBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: colour.brand, width: 1.5)),
      );
}
