import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/theme/palette.dart';
import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/widgets/maleva_widget/maleva_grid.dart';
import 'package:maleva/menu/menulist.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import '../../add/view/salesorderadd_tab.dart';
import 'sale_order_cards.dart';
import 'sale_order_filter.dart';
import '../bloc/salesorderview_bloc.dart';
import '../bloc/salesorderview_event.dart';
import '../bloc/salesorderview_state.dart';
import 'package:maleva/features/transaction/salesorder/models/sale_order_master_model.dart';
import 'package:maleva/core/theme/tokens.dart';


bool _isMobile(double width) => width <= 600;

class SaleOrderView extends StatelessWidget {
  const SaleOrderView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) =>
          SalesOrderViewBloc(ctx, sl())..add(StartupSalesOrderView()),
      child: const _SaleOrderViewBody(),
    );
  }
}

class _SaleOrderViewBody extends StatelessWidget {
  const _SaleOrderViewBody();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SalesOrderViewBloc, SalesOrderViewState>(
      builder: (context, state) {
        if (state is SalesOrderViewLoading || state is SalesOrderViewInitial) {
          return const Scaffold(
            backgroundColor: colour.surface,
            body: Center(
                child: SpinKitFoldingCube(color: colour.brand, size: 35)),
          );
        }
        if (state is SalesOrderViewError) {
          return Scaffold(
            backgroundColor: colour.surface,
            body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, color: colour.red, size: 48),
                const SizedBox(height: 12),
                Text(state.message,
                    style: AppTypography.bodyMedium(
                        color: colour.textSub, fontWeight: FontWeight.bold)),
              ]),
            ),
          );
        }
        if (state is! SalesOrderViewLoaded) return const SizedBox();

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            Navigator.pop(context);
          },
          child: Scaffold(
            backgroundColor: colour.surface,
            appBar: _SaleAppBar(state: state),
            drawer: const Menulist(),
            body: state.progress == false
                ? Center(
                    child: SpinKitFoldingCube(color: colour.brand, size: 35))
                : LayoutBuilder(
                    // phones: a card per job with a search (owner 2026-12-05); tablets keep the table
                    builder: (ctx, constraints) => _isMobile(constraints.maxWidth)
                        ? SaleOrderPhoneList(
                            jobs: state.masterList,
                            // the filters in use, each with x (tap the dates to change them)
                            header: ActiveFilterChips(state: state, onOpen: () => showSaleOrderFilter(context)),
                            onOpen: (j) => Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => SalesOrdersAdd(saleOrderId: j.Id))),
                            onDo: (j) => context.read<SalesOrderViewBloc>().add(ShareDO(j.Id, j.BillNo)),
                            onInvoice: (j) => context.read<SalesOrderViewBloc>().add(ViewInvoice(j.Id, j.BillNo)),
                          )
                        : _TabletBody(state: state, isTablet: true),
                  ),
            // the filter, and a big New sale order under it (one tap to start a job)
            floatingActionButton: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              _FilterFab(state: state),
              const SizedBox(height: 12),
              NewSaleOrderButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalesOrdersAdd()))),
            ]),
          ),
        );
      },
    );
  }
}

class _SaleAppBar extends StatelessWidget implements PreferredSizeWidget {
  final SalesOrderViewLoaded state;
  const _SaleAppBar({required this.state});

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.transparent,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              colors: [Palette.blue700, Palette.blue400],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          boxShadow: [
            BoxShadow(
                color: Color(0x551555F3), blurRadius: 12, offset: Offset(0, 4))
          ],
        ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
            color: Colors.white, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Sales Order',
              style: AppTypography.bodyLarge(
                  color: Colors.white, fontWeight: FontWeight.bold)),
          Text(AppGlobals.storagenew.getString('Username') ?? '',
              style: AppTypography.bodySmall(color: Colors.white)),
        ],
      ),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            color: Colors.white24,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white38),
          ),
          child: IconButton(
            icon: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SalesOrdersAdd())),
          ),
        ),
      ],
    );
  }
}

class _MobileBody extends StatelessWidget {
  final SalesOrderViewLoaded state;
  const _MobileBody({required this.state});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: state.masterList.isEmpty
            ? _EmptyState()
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
                itemCount: state.masterList.length,
                itemBuilder: (ctx, i) => _MobileCard(
                    model: state.masterList[i], index: i, state: state),
              ),
      ),
    ]);
  }
}

class _MobileCard extends StatelessWidget {
  final SaleOrderMasterModel model;
  final int index;
  final SalesOrderViewLoaded state;
  const _MobileCard(
      {required this.model, required this.index, required this.state});

  Color _strip() {
    final hasPickup = model.SPickupDate.toString().isNotEmpty;
    final hasETA = model.SETA.toString().isNotEmpty;
    final hasOETA = model.SOETA.toString().isNotEmpty;
    if (!hasPickup && !hasETA && !hasOETA) return colour.red;
    if (!hasPickup) return colour.yellow;
    if (hasETA || hasOETA) return colour.green;
    return model.JobMasterRefId == 10 ? colour.brand : colour.green;
  }

  bool get _expanded => state.expandedIndex == index;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<SalesOrderViewBloc>();
    final strip = _strip();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colour.border, width: 1),
        boxShadow: [
          BoxShadow(
              color: strip.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onLongPress: () => _navigateToEdit(context, model.Id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top strip
              Container(height: 4, color: strip),

              // Header: SNo, Job No & Status
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colour.brand.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Text('${index + 1}',
                              style:
                                  AppTypography.bodySmall(color: colour.brand)),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          model.BillNoDisplay.toString(),
                          style: AppTypography.bodyLarge(
                              color: colour.brandDark,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: strip.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        model.JobStatus.toString().toUpperCase(),
                        style: AppTypography.bodySmall(color: strip),
                      ),
                    ),
                  ],
                ),
              ),

              // Customer & Employee
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.business_rounded,
                            size: 14, color: colour.brand),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            model.CustomerName.toString(),
                            style: AppTypography.bodyLarge(
                                color: colour.brandDark),
                          ),
                        ),
                      ],
                    ),
                    if (model.EndCustomerName.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 20, top: 2),
                        child: Text('for ${model.EndCustomerName}',
                            style: AppTypography.bodySmall(color: colour.textSub)),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.person_outline_rounded,
                            size: 14, color: colour.textSub),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            model.EmployeeName.toString(),
                            style:
                                AppTypography.bodySmall(color: colour.textSub),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Divider(height: 1, color: colour.border),
              ),

              // Vessels Grid (2 columns)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left Column (Loading Vessel)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoCell(
                              'Loading Vessel',
                              model.Loadingvesselname.toString(),
                              Icons.directions_boat_rounded),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                  child: _infoCell(
                                      'ETA', model.SETA.toString(), null)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: _infoCell(
                                      'ETB', model.SETB.toString(), null)),
                            ],
                          )
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Right Column (Off Vessel)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoCell(
                              'Off Vessel',
                              model.Offvesselname.toString(),
                              Icons.directions_boat_outlined),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                  child: _infoCell(
                                      'OETA', model.SOETA.toString(), null)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: _infoCell(
                                      'OETB', model.SOETB.toString(), null)),
                            ],
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Port & Flight
              if (model.SPort.toString().isNotEmpty ||
                  model.FlighTime.toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      if (model.SPort.toString().isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: colour.brandLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.anchor_rounded,
                                  color: colour.brandMid, size: 12),
                              const SizedBox(width: 4),
                              Text(model.SPort.toString(),
                                  style: AppTypography.bodySmall(
                                      color: colour.brandDark)),
                            ],
                          ),
                        ),
                      if (model.FlighTime.toString().isNotEmpty) ...[
                        const SizedBox(width: 12),
                        const Icon(Icons.flight_rounded,
                            color: colour.brandMid, size: 14),
                        const SizedBox(width: 4),
                        Text(model.FlighTime.toString(),
                            style:
                                AppTypography.bodySmall(color: colour.textSub)),
                      ],
                    ],
                  ),
                ),

              // Actions
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: () => bloc.add(ExpandRow(index)),
                        icon: Icon(
                            _expanded
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 18,
                            color: colour.brand),
                        label: Text(_expanded ? 'Close' : 'Details',
                            style:
                                AppTypography.bodyLarge(color: colour.brand)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: colour.border),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            bloc.add(ShareDO(model.Id, model.BillNo)),
                        icon: const Icon(Icons.picture_as_pdf_rounded,
                            size: 16, color: Colors.white),
                        label: Text('DO',
                            style:
                                AppTypography.bodyLarge(color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: strip,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Details Panel
              if (_expanded) _DetailPanel(state: state, accent: strip),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoCell(String label, String val, IconData? icon) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: colour.textSub),
                const SizedBox(width: 4),
              ],
              Text(label,
                  style: AppTypography.bodySmall(color: colour.textSub)),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            val.isEmpty ? '—' : val,
            style: AppTypography.bodySmall(
                color: val.isEmpty ? AppTokens.surfaceBorder : colour.textMain),
          ),
        ],
      );

  void _navigateToEdit(BuildContext context, int id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalesOrdersAdd(saleOrderId: id)));
  }
}

class _TabletBody extends StatelessWidget {
  final SalesOrderViewLoaded state;
  final bool isTablet;
  const _TabletBody({required this.state, required this.isTablet});

  void _navigateToEdit(BuildContext context, int id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalesOrdersAdd(saleOrderId: id)));
  }

  @override
  Widget build(BuildContext context) {
    if (state.masterList.isEmpty) return _EmptyState();
    
    final bloc = context.read<SalesOrderViewBloc>();
    
    return MalevaGrid(
      isTablet: isTablet,
      columns: const ['S.No', 'Status', 'Handled By', 'Employee', 'L.Vessel', 'ETA', 'ETB', 'O.Vessel', 'OETA', 'OETB', 'Customer', 'Order No', 'DO', 'Invoice', 'Actions'],
      
      rows: state.masterList.asMap().entries.map((e) {
        final i = e.key;
        final item = e.value;
        
        Color strip() {
          final hasPickup = item.SPickupDate.toString().isNotEmpty;
          final hasETA = item.SETA.toString().isNotEmpty;
          final hasOETA = item.SOETA.toString().isNotEmpty;
          if (!hasPickup && !hasETA && !hasOETA) return colour.red;
          if (!hasPickup) return colour.yellow;
          if (hasETA || hasOETA) return colour.green;
          return item.JobMasterRefId == 10 ? colour.brand : colour.green;
        }
        final stripColor = strip();

        return <Widget>[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: stripColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Text('${i + 1}', style: AppTypography.bodySmall(color: stripColor)),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: stripColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stripColor.withValues(alpha: 0.25)),
            ),
            child: Text(item.JobStatus.toString().toUpperCase(), style: AppTypography.bodySmall(color: stripColor)),
          ),
          Text(item.HandledByName),
          Text(item.EmployeeName.toString()),
          Text(item.Loadingvesselname.toString()),
          Text(item.SETA.toString()),
          Text(item.SETB.toString()),
          Text(item.Offvesselname.toString()),
          Text(item.SOETA.toString()),
          Text(item.SOETB.toString()),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.CustomerName.toString(), style: AppTypography.bodySmall(color: colour.brandDark), overflow: TextOverflow.ellipsis),
              if (item.EndCustomerName.isNotEmpty)
                Text('for ${item.EndCustomerName}', style: AppTypography.bodySmall(color: colour.textSub), overflow: TextOverflow.ellipsis),
              Text(item.SPort.toString(), style: AppTypography.bodySmall(color: colour.textSub), overflow: TextOverflow.ellipsis),
            ]
          ),
          Text(item.BillNoDisplay.toString(), style: AppTypography.bodySmall(color: colour.brand)),
          GestureDetector(
            onTap: () => bloc.add(ShareDO(item.Id, item.BillNo)),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.assignment_rounded, size: 16, color: Colors.orange),
            ),
          ),
          GestureDetector(
            onTap: () => bloc.add(ViewInvoice(item.Id, item.BillNo)),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.purple.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.purple.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.receipt_long_rounded, size: 16, color: Colors.purple),
            ),
          ),
          GestureDetector(
            onTap: () => _navigateToEdit(context, item.Id),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colour.brand.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colour.brand.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.edit_rounded, size: 16, color: colour.brand),
            ),
          ),
        ];
      }).toList(),
    );
  }
}

class _TabletRow extends StatelessWidget {
  final SaleOrderMasterModel model;
  final int index;
  final SalesOrderViewLoaded state;
  const _TabletRow(
      {required this.model, required this.index, required this.state});

  Color _strip() {
    final hasPickup = model.SPickupDate.toString().isNotEmpty;
    final hasETA = model.SETA.toString().isNotEmpty;
    final hasOETA = model.SOETA.toString().isNotEmpty;
    if (!hasPickup && !hasETA && !hasOETA) return colour.red;
    if (!hasPickup) return colour.yellow;
    if (hasETA || hasOETA) return colour.green;
    return model.JobMasterRefId == 10 ? colour.brand : colour.green;
  }

  bool get _expanded => state.expandedIndex == index;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<SalesOrderViewBloc>();
    final strip = _strip();

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: strip, width: 4)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A1555F3), blurRadius: 8, offset: Offset(0, 2))
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onLongPress: () => _navigateToEdit(context, model.Id),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              // SNo
              Expanded(
                flex: 1,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: strip.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: strip.withValues(alpha: 0.3)),
                  ),
                  alignment: Alignment.center,
                  child: Text('${index + 1}',
                      style: AppTypography.bodySmall(color: strip)),
                ),
              ),
              // Status
              Expanded(
                flex: 3,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: strip.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: strip.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    model.JobStatus.toString().toUpperCase(),
                    style: AppTypography.bodySmall(color: strip),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              _tc(model.EmployeeName.toString(), flex: 4),
              _tc(model.Loadingvesselname.toString(), flex: 4),
              _tc(model.SETA.toString(), flex: 4),
              _tc(model.SETB.toString(), flex: 3),
              _tc(model.Offvesselname.toString(), flex: 4),
              _tc(model.SOETA.toString(), flex: 4),
              _tc(model.SOETB.toString(), flex: 3),
              // Customer + Port
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(model.CustomerName.toString(),
                        style: AppTypography.bodySmall(color: colour.brandDark),
                        overflow: TextOverflow.ellipsis),
                    if (model.EndCustomerName.isNotEmpty)
                      Text('for ${model.EndCustomerName}',
                          style: AppTypography.bodySmall(color: colour.textSub),
                          overflow: TextOverflow.ellipsis),
                    Text(model.SPort.toString(),
                        style: AppTypography.bodySmall(color: colour.textSub),
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  model.BillNoDisplay.toString(),
                  style: AppTypography.bodySmall(color: colour.brand),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // Actions
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _iconBtn(
                      icon: _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.expand_more_rounded,
                      color: colour.brand,
                      onTap: () => bloc.add(ExpandRow(index)),
                    ),
                    const SizedBox(width: 6),
                    _iconBtn(
                      icon: Icons.picture_as_pdf_rounded,
                      color: strip,
                      onTap: () => bloc.add(ShareDO(model.Id, model.BillNo)),
                    ),
                  ],
                ),
              ),
            ]),
          ),
          if (_expanded) _DetailPanel(state: state, accent: strip),
        ]),
      ),
    );
  }

  Widget _tc(String val, {int flex = 1}) => Expanded(
        flex: flex,
        child: Text(
          val.isEmpty ? '—' : val,
          style: AppTypography.bodySmall(
              color: val.isEmpty ? AppTokens.surfaceBorder : colour.textMain),
          overflow: TextOverflow.ellipsis,
        ),
      );

  Widget _iconBtn({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Icon(icon, color: color, size: 17),
        ),
      );

  void _navigateToEdit(BuildContext context, int id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalesOrdersAdd(saleOrderId: id)));
  }
}

class _DetailPanel extends StatelessWidget {
  final SalesOrderViewLoaded state;
  final Color accent;
  const _DetailPanel({required this.state, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTokens.surfacePage,
        border: Border(top: BorderSide(color: colour.border)),
      ),
      padding: const EdgeInsets.all(16),
      child: state.selectedDetails.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text('No items found.', style: AppTypography.bodyLarge(color: colour.textSub)),
                ),
              )
            : Builder(
                builder: (ctx) {
                  final isTablet = MediaQuery.of(ctx).size.width > 600;
                  if (isTablet) {
                    return MalevaGrid(
                      isTablet: true,
                      columns: const ['#', 'Product Code', 'Product Name', 'Quantity', 'Rate', 'Tax', 'Amount'],
                      rows: state.selectedDetails.asMap().entries.map((e) {
                        final d = e.value;
                        return [
                          MalevaGridCell((e.key + 1).toString(), isTablet: true, color: accent),
                          MalevaGridCell(d.ProductCode.toString(), isTablet: true, color: colour.brand),
                          MalevaGridCell(d.ProductName.toString(), isTablet: true),
                          MalevaGridCell(d.ItemQty.toString(), isTablet: true),
                          MalevaGridCell(d.SaleRate.toString(), isTablet: true),
                          MalevaGridCell(d.TaxAmt.toString(), isTablet: true),
                          MalevaGridCell(d.SAmount.toString(), isTablet: true, color: colour.brandDark, fw: FontWeight.w700),
                        ];
                      }).toList(),
                    );
                  }
                  
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: state.selectedDetails
                        .asMap()
                        .entries
                        .map((e) => _DetailRow(index: e.key, d: e.value, accent: accent))
                        .toList(),
                  );
                },
              ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final int index;
  final dynamic d;
  final Color accent;
  const _DetailRow(
      {required this.index, required this.d, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colour.border),
        boxShadow: const [
          BoxShadow(
              color: Color(0x05000000), blurRadius: 4, offset: Offset(0, 2))
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6)),
                      child: Text('${index + 1}',
                          style: AppTypography.bodySmall(color: accent)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.ProductCode.toString(),
                              style:
                                  AppTypography.bodySmall(color: colour.brand)),
                          const SizedBox(height: 2),
                          Text(d.ProductName.toString(),
                              style: AppTypography.bodyLarge(
                                  color: colour.textMain)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: colour.brandLight,
                    borderRadius: BorderRadius.circular(6)),
                child: Text('Qty: ${d.ItemQty}',
                    style: AppTypography.bodySmall(color: colour.brandDark)),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: colour.border),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text('Rate: ${d.SaleRate}',
                      style: AppTypography.bodySmall(color: colour.textSub)),
                  const SizedBox(width: 8),
                  Text('Tax: ${d.TaxAmt}',
                      style: AppTypography.bodySmall(color: colour.textSub)),
                ],
              ),
              Text('Amt: ${d.SAmount}',
                  style: AppTypography.bodyLarge(color: colour.brandDark)),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
              color: colour.brandLight,
              borderRadius: BorderRadius.circular(40)),
          child: const Icon(Icons.inbox_rounded, color: colour.brand, size: 40),
        ),
        const SizedBox(height: 16),
        Text('No Records Found',
            style: AppTypography.bodyMedium(
                color: colour.textSub, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('Adjust your filter to see results',
            style: AppTypography.bodySmall(
                color: colour.textSub.withValues(alpha: 0.6))),
      ]),
    );
  }
}

class _FilterFab extends StatelessWidget {
  final SalesOrderViewLoaded state;
  const _FilterFab({required this.state});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: 'sale-order-filter',
      tooltip: 'Filter',
      onPressed: () => _open(context),
      backgroundColor: colour.brand,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
    );
  }

  // the simple filter (sale_order_filter.dart, owner 2026-12-05)
  void _open(BuildContext ctx) => showSaleOrderFilter(ctx);
}

