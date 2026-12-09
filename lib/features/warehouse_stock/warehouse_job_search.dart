import 'package:flutter/material.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

/// The job number search on the warehouse home (owner 2026-11-26), the same as the web: type a job no (or part of
/// it), Search or the keyboard's search key opens Warehouse Stock already searched for it, so every WR of the job is
/// found, not only the ones on the home lists.
class WarehouseJobSearch extends StatefulWidget {
  const WarehouseJobSearch({super.key, required this.onSearch});

  /// Called with the cleaned job number (trimmed, upper case).
  final ValueChanged<String> onSearch;

  @override
  State<WarehouseJobSearch> createState() => _WarehouseJobSearchState();
}

class _WarehouseJobSearchState extends State<WarehouseJobSearch> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _go() {
    final job = warehouseCleanJobNo(_text.text);
    if (job.isEmpty) return;
    FocusScope.of(context).unfocus();
    widget.onSearch(job);
  }

  @override
  Widget build(BuildContext context) {
    final empty = warehouseCleanJobNo(_text.text).isEmpty;
    return Row(children: [
      Expanded(
        child: TextField(
          key: const ValueKey('wb-job-search'),
          controller: _text,
          textInputAction: TextInputAction.search,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _go(),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search, size: 20),
            hintText: 'Find job no, e.g. MY002607012',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      const SizedBox(width: 8),
      FilledButton(key: const ValueKey('wb-job-search-go'), onPressed: empty ? null : _go, child: const Text('Search')),
    ]);
  }
}
