import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/config/app_config.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/safety/safety_equipment_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'driver_safety_form.dart';
import 'safety_text.dart';

/// The driver's language choice, kept by the Today tab (today_trips_tab.dart `_malayKey`).
const _malayKey = 'today_trips_malay_v1';

/// The driver's Safety tab (form F-ICOP-01, owner 2026-11-06): NEW FORM, and the driver's sent forms with their status.
/// A sent form is shown read only; it can never be changed. When Maintenance asks to redo, the driver sends a new one.
class DriverSafetyTab extends StatefulWidget {
  const DriverSafetyTab({super.key});

  @override
  State<DriverSafetyTab> createState() => _DriverSafetyTabState();
}

class _DriverSafetyTabState extends State<DriverSafetyTab> {
  static final _when = DateFormat('dd/MM/yyyy HH:mm');
  SafetyText _t = const SafetyText(false);
  List<SafetyHandover> _forms = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _t = SafetyText(prefs.getBool(_malayKey) ?? false));
    });
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final forms = await sl<SafetyEquipmentApi>().myForms();
      if (mounted) setState(() => _forms = forms);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _newForm() async {
    final sent = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => DriverSafetyForm(text: _t)));
    if (sent == true) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_t.sent)));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Px.brand),
              onPressed: _newForm,
              icon: const Icon(Icons.health_and_safety_outlined),
              label: Text(_t.newForm, style: Px.t(16, weight: FontWeight.w800, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 16),
          Text(_t.myForms, style: Px.title),
          const SizedBox(height: 8),
          if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (!_loading && _error != null) Text(_error!, style: Px.t(13, color: Px.red)),
          if (!_loading && _error == null && _forms.isEmpty) Text(_t.noForms, style: Px.small),
          for (final f in _forms) _formCard(f),
        ],
      ),
    );
  }

  Widget _formCard(SafetyHandover f) {
    final (color, soft) = switch (f.status) {
      'CONFIRMED' => (Px.green, Px.greenSoft),
      'REDO' => (Px.red, Px.redSoft),
      _ => (Px.amber, Px.amberSoft),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Px.line)),
      elevation: 0,
      child: ListTile(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _SentFormView(form: f, text: _t))),
        title: Text('${f.number} · ${f.truckName}', style: Px.t(15, weight: FontWeight.w700)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(f.submittedAt == null ? '' : _when.format(f.submittedAt!), style: Px.small),
          if (f.shortItems > 0) Text(_t.shortCount(f.shortItems), style: Px.t(12, color: Px.red, weight: FontWeight.w700)),
          if (f.status == 'REDO' && (f.reviewNote ?? '').isNotEmpty)
            Text(f.reviewNote!, style: Px.t(12, color: Px.red)),
        ]),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(999)),
          child: Text(_t.status(f.status), style: Px.t(11, weight: FontWeight.w700, color: color)),
        ),
      ),
    );
  }
}

/// A sent form, read only.
class _SentFormView extends StatelessWidget {
  const _SentFormView({required this.form, required this.text});

  final SafetyHandover form;
  final SafetyText text;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Px.page,
      appBar: AppBar(title: Text('${form.number} · ${form.truckName}')),
      body: FutureBuilder<List<SafetyLine>>(
        future: sl<SafetyEquipmentApi>().lines(form.id),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('${snap.error}', style: Px.t(13, color: Px.red)));
          final lines = snap.data ?? const [];
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Text(text.locked, style: Px.small),
              const SizedBox(height: 8),
              for (final l in lines)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: l.belowExpected ? Px.red : Px.line)),
                  child: ListTile(
                    leading: l.photoPath == null
                        ? const Icon(Icons.no_photography_outlined)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network('${AppConfig.javaBaseUrl}${l.photoPath}',
                                width: 56, height: 56, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined)),
                          ),
                    title: Text(l.itemName, style: Px.t(14, weight: FontWeight.w600)),
                    subtitle: Text(
                        [text.unitCount(l.units), if ((l.serialNo ?? '').isNotEmpty) 'S/N ${l.serialNo}'].join(' · '),
                        style: Px.t(12, color: l.belowExpected ? Px.red : Px.sub)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
