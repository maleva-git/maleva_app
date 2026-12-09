import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/widgets/ui/ui.dart';
import 'package:maleva/features/planning/bloc/plan_cubit.dart';
import 'package:maleva/features/planning/bloc/plan_state.dart';
import 'package:maleva/features/planning/data/plan_truck_use.dart';
import 'package:maleva/features/planning/models/plan_line.dart';
import 'package:maleva/features/planning/view/phone/phone_by_truck_view.dart';
import 'package:maleva/features/planning/view/phone/phone_job_page.dart';
import 'package:maleva/features/planning/widgets/assign_picker.dart';
import 'package:maleva/features/planning/widgets/filter_form.dart';
import 'package:maleva/features/planning/widgets/job_card.dart';
import 'package:maleva/features/planning/widgets/plan_bars.dart';
import 'package:maleva/features/planning/widgets/plan_flows.dart';
import 'package:maleva/features/planning/widgets/phone_plan_bars.dart';
import 'package:maleva/features/planning/widgets/plan_menu.dart';

/// The plan on a phone: the plan's day, trucks used, filter chips, find bar and a Jobs / By truck
/// switch; long press or the select button starts multi-select; changes wait in the sticky Save bar.
class PhonePlanView extends StatefulWidget {
  const PhonePlanView({super.key});

  @override
  State<PhonePlanView> createState() => _PhonePlanViewState();
}

class _PhonePlanViewState extends State<PhonePlanView> {
  bool _selecting = false;

  /// Jobs (the cards) or By truck (one card per truck).
  bool _byTruck = false;

  Future<void> _openFilters(BuildContext context) async {
    final cubit = context.read<PlanCubit>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (ctx) => MalevaThemeScope(
        child: BlocProvider.value(
          value: cubit,
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.9,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
                child: Row(children: [
                  const Expanded(child: Text('Search & filters', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                ]),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
                  child: const FilterForm(),
                ),
              ),
              BlocBuilder<PlanCubit, PlanState>(
                builder: (ctx, s) => StickyActionBar(actions: [
                  OutlinedButton(onPressed: () => clearFilters(cubit), child: const Text('Clear all')),
                  FilledButton.icon(
                    onPressed: s.searching
                        ? null
                        : () async {
                            await cubit.search();
                            if (ctx.mounted && cubit.state.searchError == null) Navigator.pop(ctx);
                          },
                    icon: s.searching
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.search),
                    label: const Text('Search'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  void _openJob(BuildContext context, PlanLine row) {
    final cubit = context.read<PlanCubit>();
    cubit.selectRow(row.uid);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MalevaThemeScope(child: BlocProvider.value(value: cubit, child: PhoneJobPage(uid: row.uid))),
    ));
  }

  /// The job cards. With [reorderable], each card has the S.NO grip on its right: press and drag
  /// it up or down, like the web grid's S.NO handle; only the order changes.
  Widget _jobList({required bool reorderable, required int count, required void Function(int, int) onReorder, required IndexedWidgetBuilder itemBuilder}) {
    if (!reorderable) {
      return SliverList.separated(itemCount: count, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: itemBuilder);
    }
    return SliverReorderableList(
      itemCount: count,
      onReorderItem: onReorder,
      proxyDecorator: (child, _, __) => Material(elevation: 8, borderRadius: BorderRadius.circular(16), color: Colors.transparent, child: child),
      itemBuilder: (context, i) {
        final mc = context.mc;
        final card = itemBuilder(context, i);
        return Padding(
          key: ValueKey('phone-row-${card.key}'),
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(child: card),
            ReorderableDragStartListener(
              index: i,
              child: Semantics(
                label: 'Drag to reorder, row ${i + 1}',
                child: SizedBox(
                  width: 44,
                  height: 72,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: mc.muted)),
                    Icon(Icons.drag_indicator, color: mc.faint),
                  ]),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<PlanCubit, PlanState>(builder: (context, s) {
        final cubit = context.read<PlanCubit>();
        final visible = s.visibleRows;
        final filters = activeFilters(cubit, s);
        final canWrite = s.access.canWrite;
        final selecting = _selecting && canWrite;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: PlanTitle(state: s),
            actions: [
              IconButton(
                tooltip: 'Search and filters, ${filters.length} active',
                onPressed: () => _openFilters(context),
                icon: Badge(isLabelVisible: filters.isNotEmpty, label: Text('${filters.length}'), child: const Icon(Icons.tune)),
              ),
              if (canWrite)
                IconButton(
                  tooltip: selecting ? 'Done selecting' : 'Select jobs',
                  onPressed: () => setState(() => _selecting = !_selecting),
                  icon: Icon(selecting ? Icons.check_box : Icons.check_box_outlined),
                ),
              PlanMenuButton(state: s),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: cubit.refresh,
            child: CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                sliver: SliverList.list(children: [
                  if (!canWrite) ...[const AccessBanner(), const SizedBox(height: 10)],
                  PlanDayBar(state: s, onOpenFilters: () => _openFilters(context)),
                  const SizedBox(height: 12),
                  TrucksUsedBar(use: PlanTruckUse.of(s.rows, s.trucks)),
                  const SizedBox(height: 10),
                  if (filters.isNotEmpty) ...[FilterChipsBar(filters: filters, onClearAll: () => clearFilters(cubit)), const SizedBox(height: 8)],
                  PlanFilterChips(state: s),
                  const SizedBox(height: 8),
                  const FindBar(hint: 'Find truck, driver, customer, job'),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('Jobs'), icon: Icon(Icons.view_agenda_outlined)),
                          ButtonSegment(value: true, label: Text('By truck'), icon: Icon(Icons.local_shipping_outlined)),
                        ],
                        selected: {_byTruck},
                        onSelectionChanged: (v) => setState(() => _byTruck = v.first),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text('Showing ${visible.length} of ${s.rows.length} jobs${s.tickedCount > 0 ? ' · ${s.tickedCount} selected' : ''}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.mc.muted)),
                ]),
              ),
              if (s.searching || s.fetchingPlan)
                const SliverFillRemaining(child: SkeletonList(count: 4))
              else if (s.rows.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    title: 'No jobs on this plan yet',
                    message: 'Search for jobs to plan, or open a plan by its number.',
                    icon: Icons.local_shipping_outlined,
                    actionLabel: 'Search & filters',
                    onAction: () => _openFilters(context),
                  ),
                )
              else if (_byTruck && !selecting)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: PhoneByTruckSliver(state: s, rows: visible, selecting: selecting, onOpenJob: (r) => _openJob(context, r)),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: _jobList(
                    reorderable: canWrite && !selecting && s.tile == TileFilter.all && s.find.trim().isEmpty,
                    count: visible.length,
                    onReorder: cubit.reorder,
                    itemBuilder: (context, i) {
                      final r = visible[i];
                      final card = JobCard(
                        row: r,
                        state: s,
                        selecting: selecting,
                        onTap: selecting ? () => cubit.toggleTick(r.uid) : () => _openJob(context, r),
                        onLongPress: canWrite
                            ? () {
                                setState(() => _selecting = true);
                                cubit.toggleTick(r.uid);
                              }
                            : null,
                        onTruck: canWrite ? () => AssignPicker.truck(context, {r.uid}) : null,
                        onDriver: canWrite ? () => AssignPicker.driver(context, {r.uid}) : null,
                        onRti: () => PlanFlows.openRti(context, r),
                      );
                      if (!canWrite || selecting) return card;
                      return Dismissible(
                        key: ValueKey('swipe-${r.uid}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          decoration: BoxDecoration(color: context.mc.dangerSoft, borderRadius: BorderRadius.circular(16)),
                          child: Icon(Icons.delete_outline, color: context.cs.error),
                        ),
                        confirmDismiss: (_) async {
                          await PlanFlows.remove(context, r.uid);
                          return false;
                        },
                        child: card,
                      );
                    },
                  ),
                ),
            ]),
          ),
          bottomNavigationBar: selecting
              ? Material(
                  color: context.cs.surface,
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: context.mc.outline))),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 8, 12),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Row(children: [
                            Expanded(child: Text('${s.tickedCount} selected', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                            TextButton(onPressed: () => setState(() => _selecting = false), child: const Text('Done')),
                          ]),
                          SelectionActions(state: s, compact: true),
                        ]),
                      ),
                    ),
                  ),
                )
              : SaveBar(state: s),
        );
      });
}
