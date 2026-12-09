import 'package:maleva/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/menu/menulist.dart';
import '../../view/bloc/fuelentryview_bloc.dart';
import '../../view/bloc/fuelentryview_event.dart';
import '../../view/view/fuelentryview_tab.dart';
import '../bloc/fuel_entry_validation.dart';
import '../bloc/fuelentry_bloc.dart';
import '../bloc/fuelentry_event.dart';
import '../bloc/fuelentry_state.dart';
import 'package:maleva/core/theme/tokens.dart';

// ─── Design Tokens ────────────────────────────────────────────────────────────

const kGradient = LinearGradient(
  colors: [AppTokens.brandGradientStart, AppTokens.brandGradientEnd],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const double kTabletBreak = 600;

// ─── Root ─────────────────────────────────────────────────────────────────────
class FuelEntry extends StatelessWidget {
  const FuelEntry({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FuelEntryBloc()..add(FuelEntryStarted()),
      child: const _FuelEntryPage(),
    );
  }
}

// ─── Page ─────────────────────────────────────────────────────────────────────
class _FuelEntryPage extends StatelessWidget {
  const _FuelEntryPage();

  @override
  Widget build(BuildContext context) {
    final userName = AppGlobals.storagenew.getString('Username') ?? '';

    return BlocListener<FuelEntryBloc, FuelEntryState>(
      listener: (context, state) async {
        if (state is FuelEntrySaveSuccess) {
          await ConfirmationOK('Saved Successfully', context);
        }
        if (state is FuelEntryError) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message,
                  style: AppTypography.bodyLarge(color: Colors.white)),
              backgroundColor: AppTokens.appBarBg,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          );
        }
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          Navigator.pop(context);
        },
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          backgroundColor: AppTokens.surfacePage,
          appBar: _buildAppBar(context, userName),
          drawer: const Menulist(),
          body: BlocBuilder<FuelEntryBloc, FuelEntryState>(
            builder: (context, state) {
              if (state is FuelEntryInitial || state is FuelEntryLoading) {
                return Center(
                  child: SpinKitFoldingCube(
                      color: AppTokens.brandGradientEnd, size: 35),
                );
              }
              if (state is FuelEntryLoaded) {
                return _FuelEntryBody(state: state);
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, String userName) {
    return AppBar(
      automaticallyImplyLeading: false,
      elevation: 0,
      toolbarHeight: 62,
      flexibleSpace:
          Container(decoration: const BoxDecoration(gradient: kGradient)),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        color: Colors.white,
        onPressed: () => Navigator.pop(context),
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Fuel Entry',
              style: AppTypography.bodyLarge(
                  color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(userName, style: AppTypography.bodySmall(color: Colors.white)),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12, top: 10, bottom: 10),
          child: _AppBarButton(
            label: 'View',
            onPressed: () => Navigator.push(
              context,
              /*     MaterialPageRoute(
                  builder: (_) => const FuelEntryView()),*/

              MaterialPageRoute(
                builder: (context) => BlocProvider(
                  create: (context) =>
                      FuelEntryViewBloc()..add(FuelEntryViewStarted()),
                  child: const FuelEntryView(),
                ),
              ),
            ),
          ),
        ),
      ],
      iconTheme: const IconThemeData(color: Colors.white),
    );
  }
}

// ─── Body ─────────────────────────────────────────────────────────────────────
class _FuelEntryBody extends StatelessWidget {
  final FuelEntryLoaded state;
  const _FuelEntryBody({required this.state});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth > kTabletBreak;
        // Tablet: centre the form card with proportional padding
        final hPad = isTablet ? constraints.maxWidth * 0.15 : 0.0;

        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: isTablet
                ? _FuelEntryCard(state: state, isTablet: true)
                : _FuelEntryCard(state: state, isTablet: false),
          ),
        );
      },
    );
  }
}

// ─── Form Card ────────────────────────────────────────────────────────────────
class _FuelEntryCard extends StatelessWidget {
  final FuelEntryLoaded state;
  final bool isTablet;
  const _FuelEntryCard({required this.state, required this.isTablet});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(
          isTablet ? 0 : 14, isTablet ? 32 : 20, isTablet ? 0 : 14, 24),
      decoration: isTablet
          ? BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTokens.surfaceBorder, width: 0.5),
              boxShadow: [
                BoxShadow(
                  color: AppTokens.brandGradientStart.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 6),
                ),
              ],
            )
          : null,
      padding: isTablet ? const EdgeInsets.all(32) : EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Truck name banner ───────────────────────
          _TruckBanner(state: state),
          SizedBox(height: isTablet ? 24 : 20),

          // ── Vehicle (employee entry) ────────────────
          if (!state.isDriver && state.vehicles.length > 1) ...[
            _FormRow(
              label: 'Vehicle',
              isTablet: isTablet,
              child: _VehiclePicker(state: state),
            ),
            SizedBox(height: isTablet ? 16 : 12),
          ],

          // ── Entry No (read-only) ─────────────────────
          _FormRow(
            label: 'Entry No',
            isTablet: isTablet,
            child: _ReadonlyField(value: state.fuelNo, isTablet: isTablet),
          ),
          SizedBox(height: isTablet ? 16 : 12),

          // ── Entry Date ──────────────────────────────
          _FormRow(
            label: 'Entry Date',
            isTablet: isTablet,
            child: _DateField(state: state, isTablet: isTablet),
          ),
          SizedBox(height: isTablet ? 16 : 12),

          // ── Liter ───────────────────────────────────
          _FormRow(
            label: 'Liter',
            isTablet: isTablet,
            child: _NumberField(
              hint: 'Liter',
              value: state.liter,
              isTablet: isTablet,
              onChanged: (v) =>
                  context.read<FuelEntryBloc>().add(FuelEntryLiterChanged(v)),
            ),
          ),
          SizedBox(height: isTablet ? 16 : 12),

          // ── Amount ──────────────────────────────────
          _FormRow(
            label: 'Amount',
            isTablet: isTablet,
            child: _NumberField(
              hint: 'Amount',
              value: state.amount,
              isTablet: isTablet,
              onChanged: (v) =>
                  context.read<FuelEntryBloc>().add(FuelEntryAmountChanged(v)),
            ),
          ),
          // what was typed, read back: a missing decimal point shows before Save
          _ReceiptReadBack(liter: state.liter, amount: state.amount),
          SizedBox(height: isTablet ? 28 : 20),

          // ── Save button ─────────────────────────────
          Align(
            alignment: isTablet ? Alignment.center : Alignment.centerLeft,
            child: _SaveButton(
              isTablet: isTablet,
              onPressed: () {
                final s = context.read<FuelEntryBloc>().state;
                if (s is! FuelEntryLoaded) return;
                final problem = (!s.isDriver && s.truckRefId == 0)
                    ? (s.vehicles.isEmpty
                        ? 'No vehicle is given to you for fuel entry. Ask the office to add it.'
                        : 'Select the vehicle you filled.')
                    : FuelEntryValidation.form(liter: s.liter, amount: s.amount);
                if (problem != null) {
                  toastMsg(problem, '', context);
                  return;
                }
                ConfirmationMsgYesNo(
                        context, 'Do You Want to Save Fuel Entry ?')
                    .then((ok) {
                  if (ok == true) {
                    if (!context.mounted) return;
                    context.read<FuelEntryBloc>().add(FuelEntrySaveRequested());
                  }
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Truck Banner ─────────────────────────────────────────────────────────────
/// A driver's truck from their record, or the employee's picked vehicle.
class _TruckBanner extends StatelessWidget {
  final FuelEntryLoaded state;
  const _TruckBanner({required this.state});

  String get _text {
    if (state.isDriver) return 'Truck: ${AppGlobals.DriverTruckName}';
    if (state.vehicles.isEmpty) return 'No vehicle given to you';
    final name = state.truckName;
    return name.isEmpty ? 'Select your vehicle' : 'Vehicle: $name';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: kGradient,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_shipping_outlined,
              size: 22, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _text,
              style: AppTypography.heading1(color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Vehicle Picker (employee entry) ──────────────────────────────────────────
/// The company vehicles the office gave this employee (Employee Master → Fuel vehicles).
class _VehiclePicker extends StatelessWidget {
  final FuelEntryLoaded state;
  const _VehiclePicker({required this.state});

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int>(
      initialValue: state.truckRefId == 0 ? null : state.truckRefId,
      isExpanded: true,
      hint: Text('Select vehicle',
          style: AppTypography.bodySmall(color: AppTokens.textMuted)),
      style: AppTypography.bodySmall(color: AppTokens.textPrimary),
      items: [
        for (final v in state.vehicles)
          DropdownMenuItem(value: v.truckRefId, child: Text(v.truckName, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (id) {
        if (id != null) context.read<FuelEntryBloc>().add(FuelEntryVehicleChanged(id));
      },
      decoration: InputDecoration(
        filled: true,
        fillColor: AppTokens.surfaceDetail,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppTokens.surfaceBorder, width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppTokens.brandGradientEnd, width: 1.5),
        ),
      ),
    );
  }
}

// ─── Form Row (label + input) ─────────────────────────────────────────────────
class _FormRow extends StatelessWidget {
  final String label;
  final Widget child;
  final bool isTablet;

  const _FormRow({
    required this.label,
    required this.child,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    // Tablet: label on left, input takes remaining space
    if (isTablet) {
      return Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: AppTypography.bodySmall(color: AppTokens.textPrimary),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(child: child),
        ],
      );
    }
    // Mobile: label above input
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: AppTypography.bodySmall(color: AppTokens.textPrimary)),
        const SizedBox(height: 5),
        child,
      ],
    );
  }
}

// ─── Read-only fuel No field ──────────────────────────────────────────────────
class _ReadonlyField extends StatelessWidget {
  final String value;
  final bool isTablet;
  const _ReadonlyField({required this.value, required this.isTablet});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: AppTokens.surfaceChip,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTokens.surfaceBorder, width: 0.5),
      ),
      child: Text(
        value.isEmpty ? '—' : value,
        textAlign: TextAlign.center,
        style: AppTypography.bodySmall(color: AppTokens.brandGradientStart),
      ),
    );
  }
}

// ─── Date Field ───────────────────────────────────────────────────────────────
class _DateField extends StatelessWidget {
  final FuelEntryLoaded state;
  final bool isTablet;
  const _DateField({required this.state, required this.isTablet});

  @override
  Widget build(BuildContext context) {
    String display;
    try {
      display = DateFormat('dd-MM-yy').format(DateTime.parse(state.date));
    } catch (_) {
      display = state.date;
    }

    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(1900),
          lastDate: DateTime(2050),
          builder: (ctx, child) => Theme(
            data: Theme.of(ctx).copyWith(
              colorScheme: const ColorScheme.light(
                primary: AppTokens.brandGradientStart,
                onPrimary: Colors.white,
                surface: Colors.white,
                onSurface: AppTokens.textPrimary,
              ),
            ),
            child: child!,
          ),
        );
        if (picked != null) {
          if (!context.mounted) return;
          context.read<FuelEntryBloc>().add(
              FuelEntryDateChanged(DateFormat('yyyy-MM-dd').format(picked)));
        }
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppTokens.surfaceDetail,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTokens.surfaceBorder, width: 0.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                display,
                style: AppTypography.bodySmall(color: AppTokens.textPrimary),
              ),
            ),
            const Icon(Icons.calendar_month_outlined,
                size: 20, color: AppTokens.brandGradientEnd),
          ],
        ),
      ),
    );
  }
}

// ─── Number Text Field ────────────────────────────────────────────────────────
class _NumberField extends StatefulWidget {
  final String hint;
  final String value;
  final bool isTablet;
  final void Function(String) onChanged;

  const _NumberField({
    required this.hint,
    required this.value,
    required this.isTablet,
    required this.onChanged,
  });

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(_NumberField old) {
    super.didUpdateWidget(old);
    if (widget.value != _ctrl.text) {
      _ctrl.text = widget.value;
      _ctrl.selection = TextSelection.collapsed(offset: widget.value.length);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      // digits and one decimal point (or comma) only: no minus sign, letters or spaces
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*'))],
      textInputAction: TextInputAction.done,
      onChanged: widget.onChanged,
      style: AppTypography.bodySmall(color: AppTokens.textPrimary),
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: AppTypography.bodySmall(color: AppTokens.textMuted),
        filled: true,
        fillColor: AppTokens.surfaceDetail,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:
              const BorderSide(color: AppTokens.surfaceBorder, width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:
              const BorderSide(color: AppTokens.brandGradientEnd, width: 1.5),
        ),
      ),
    );
  }
}

// ─── Receipt read back ────────────────────────────────────────────────────────
/// The amount with its comma and the price per litre, so a missing decimal point shows before Save. Blocks nothing.
class _ReceiptReadBack extends StatelessWidget {
  final String liter;
  final String amount;
  const _ReceiptReadBack({required this.liter, required this.amount});

  @override
  Widget build(BuildContext context) {
    final rate = FuelEntryValidation.rate(liter: liter, amount: amount);
    if (rate == null) return const SizedBox.shrink();
    final paid = NumberFormat('#,##0.00').format(FuelEntryValidation.parse(amount));
    return Padding(
      key: const Key('fuel_receipt_read_back'),
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        'RM $paid  ·  RM ${rate.toStringAsFixed(2)} per litre',
        style: AppTypography.bodySmall(color: AppTokens.textMuted),
      ),
    );
  }
}

// ─── Save Button ──────────────────────────────────────────────────────────────
class _SaveButton extends StatelessWidget {
  final bool isTablet;
  final VoidCallback onPressed;
  const _SaveButton({required this.isTablet, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: isTablet ? 200 : null,
      height: isTablet ? 52 : 48,
      decoration: BoxDecoration(
        gradient: kGradient,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppTokens.brandGradientStart.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Center(
            child: Text(
              'Save',
              style: AppTypography.bodyLarge(
                  color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── AppBar Button ────────────────────────────────────────────────────────────
class _AppBarButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const _AppBarButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.4), width: 0.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(label,
                style: AppTypography.bodyLarge(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }
}
