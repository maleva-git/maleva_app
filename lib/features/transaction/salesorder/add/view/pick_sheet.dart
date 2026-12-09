import 'package:flutter/material.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/theme/app_typography.dart';

// Picking a customer, job type or job status on the sale order form without leaving it (owner 2026-12-05: "select
// job type goes to another page, I do not need that"). A sheet slides up over the form with a search box, the
// current choice ticked, recent picks first, and closes on a tap. The lists come from the same shared Java lookups
// the old pages used.

/// One row of the sheet.
class PickOption<T> {
  const PickOption(this.value, this.label, {this.note, this.leading, this.keywords = ''});

  final T value;
  final String label;

  /// A small grey line under the label ("Now", "Next step").
  final String? note;

  /// Shown before the label (a step number, a tick); a plain dot when null.
  final Widget? leading;

  /// Searched too, not shown (a product's code).
  final String keywords;
}

/// Words typed in any order all match: "nor uk" finds "NORBULK SHIPPING UK LTD".
bool pickMatches(String label, String query) {
  final words = query.toUpperCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final text = label.toUpperCase();
  return words.every(text.contains);
}

/// Opens the sheet. [options] gives the rows now (it is called again after [refresh]); [refresh] reloads the list
/// from the server in the background (the rows already known show at once). [selected] is ticked; [recent] are the
/// labels picked last, listed first under "Recent" while nothing is typed. Null when closed without a pick.
Future<T?> showPickSheet<T>(
  BuildContext context, {
  required String title,
  required String searchHint,
  required List<PickOption<T>> Function() options,
  Future<void> Function()? refresh,
  bool Function(T value)? selected,
  List<String> recent = const [],
  bool autofocus = false,
  IconData icon = Icons.list_alt_rounded,
}) {
  FocusScope.of(context).unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PickSheet<T>(
      title: title,
      searchHint: searchHint,
      options: options,
      refresh: refresh,
      selected: selected,
      recent: recent,
      autofocus: autofocus,
      icon: icon,
    ),
  );
}

class _PickSheet<T> extends StatefulWidget {
  const _PickSheet({
    required this.title,
    required this.searchHint,
    required this.options,
    required this.refresh,
    required this.selected,
    required this.recent,
    required this.autofocus,
    required this.icon,
  });

  final String title;
  final String searchHint;
  final List<PickOption<T>> Function() options;
  final Future<void> Function()? refresh;
  final bool Function(T value)? selected;
  final List<String> recent;
  final bool autofocus;
  final IconData icon;

  @override
  State<_PickSheet<T>> createState() => _PickSheetState<T>();
}

class _PickSheetState<T> extends State<_PickSheet<T>> {
  final _search = TextEditingController();
  late List<PickOption<T>> _all;
  bool _loading = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    // the rows known now first: a refresh may empty the list while it reloads
    _all = widget.options();
    final refresh = widget.refresh;
    if (refresh != null) {
      _loading = true;
      final known = _all;
      refresh().catchError((Object e) {
        // the list already known stays; the user can still pick
        debugPrint('pick sheet reload: $e');
      }).whenComplete(() {
        if (!mounted) return;
        setState(() {
          final fresh = widget.options();
          // a failed reload keeps what was known
          _all = fresh.isEmpty ? known : fresh;
          _loading = false;
        });
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _query.isEmpty ? _all : _all.where((o) => pickMatches('${o.label} ${o.keywords}', _query)).toList();
    final recent = _query.isEmpty
        ? [
            for (final label in widget.recent)
              ..._all.where((o) => o.label == label).take(1),
          ]
        : <PickOption<T>>[];
    final searchable = _all.length > 8 || widget.autofocus;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: searchable ? 0.9 : 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(children: [
          const SizedBox(height: 8),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: colour.border, borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 6, 4),
            child: Row(children: [
              Expanded(child: Text(widget.title, style: AppTypography.heading2(color: colour.brandDark))),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
            ]),
          ),
          if (searchable)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                key: const Key('pick-search'),
                controller: _search,
                autofocus: widget.autofocus,
                textCapitalization: TextCapitalization.characters,
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search_rounded, color: colour.brand),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() {
                            _search.clear();
                            _query = '';
                          }),
                        ),
                  filled: true,
                  fillColor: colour.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
            ),
          Expanded(
            child: shown.isEmpty
                ? _Empty(loading: _loading, query: _query)
                : ListView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      if (recent.isNotEmpty) ...[
                        const _Heading('Recent'),
                        for (final o in recent) _row(o, isRecent: true),
                        _Heading(_query.isEmpty ? 'All' : 'Results'),
                      ] else if (_query.isNotEmpty)
                        _Heading('${shown.length} found'),
                      for (final o in shown) _row(o),
                    ],
                  ),
          ),
        ]),
      ),
    );
  }

  Widget _row(PickOption<T> o, {bool isRecent = false}) {
    final on = widget.selected?.call(o.value) ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: on ? colour.brandLight : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('pick-${isRecent ? 'recent-' : ''}${o.label}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.pop(context, o.value),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on ? colour.brand.withValues(alpha: 0.4) : colour.border),
            ),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: colour.brandLight, shape: BoxShape.circle),
                child: o.leading ??
                    Icon(isRecent ? Icons.history_rounded : widget.icon, size: 18, color: colour.brand),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.label,
                      style: AppTypography.bodyLarge(color: colour.textMain, fontWeight: on ? FontWeight.bold : null)),
                  if (o.note != null) Text(o.note!, style: AppTypography.bodySmall(color: colour.textSub)),
                ]),
              ),
              if (on) const Icon(Icons.check_circle_rounded, color: colour.brand, size: 22),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 2),
        child: Text(text.toUpperCase(),
            style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.6)),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.loading, required this.query});
  final bool loading;
  final String query;

  @override
  Widget build(BuildContext context) => Center(
        child: loading
            ? const CircularProgressIndicator()
            : Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.search_off_rounded, size: 48, color: colour.border),
                const SizedBox(height: 8),
                Text(query.isEmpty ? 'Nothing to choose' : 'No match for "$query"',
                    style: AppTypography.bodyLarge(color: colour.textSub)),
              ]),
      );
}
