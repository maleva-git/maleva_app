import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/di/injection.dart';

import 'berth_alarm_api.dart';

/// The ring screen of the vessel berth alarm (owner 2026-11-24): the vessel berthing, the port, the ETB with the
/// minutes left, every job on it with the employee who created / handles it, who was rung, and the big "I got it"
/// button that stops the ringing for me. With no [alarmId] it lists my alarms of the last hours.
class BerthAlarmPage extends StatefulWidget {
  const BerthAlarmPage({super.key, this.alarmId, this.api});

  final int? alarmId;
  final BerthAlarmApi? api;

  @override
  State<BerthAlarmPage> createState() => _BerthAlarmPageState();
}

class _BerthAlarmPageState extends State<BerthAlarmPage> {
  late final BerthAlarmApi _api = widget.api ?? sl<BerthAlarmApi>();
  List<BerthAlarm> _alarms = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _load();
    // the minutes left go down while the screen is open
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = widget.alarmId;
      final alarms = id == null ? await _api.mine() : [await _api.one(id)];
      if (!mounted) return;
      setState(() => _alarms = alarms);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _gotIt(BerthAlarm alarm) async {
    setState(() => _saving = true);
    try {
      final saved = await _api.gotIt(alarm.id);
      if (!mounted) return;
      setState(() => _alarms = [for (final a in _alarms) a.id == saved.id ? saved : a]);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Got it. The alarm stops ringing for you.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not saved: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4F2),
      appBar: AppBar(
        backgroundColor: const Color(0xFFB71C1C),
        foregroundColor: Colors.white,
        title: const Text('Vessel berthing alarm'),
        actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh')],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading && _alarms.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_error != null && _alarms.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('Try again')),
          ]),
        ),
      );
    }
    if (_alarms.isEmpty) return const Center(child: Text('No vessel berthing alarm for you now.'));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [for (final alarm in _alarms) _AlarmCard(alarm: alarm, saving: _saving, onGotIt: () => _gotIt(alarm))],
      ),
    );
  }
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard({required this.alarm, required this.saving, required this.onGotIt});

  final BerthAlarm alarm;
  final bool saving;
  final VoidCallback onGotIt;

  static final DateFormat _time = DateFormat('HH:mm');
  static final DateFormat _dayTime = DateFormat('dd/MM/yyyy HH:mm');

  String _left(DateTime? etb) {
    if (etb == null) return '';
    final minutes = etb.difference(DateTime.now()).inMinutes;
    if (minutes > 1) return 'in $minutes min';
    if (minutes >= -1) return 'now';
    return '${-minutes} min ago';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final etb = alarm.etb;
    final waiting = alarm.waitingForMe;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: waiting ? const Color(0xFFB71C1C) : Colors.grey.shade300, width: waiting ? 2 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.anchor, color: waiting ? const Color(0xFFB71C1C) : Colors.grey, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Text(alarm.vesselName,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 10),
          Text(etb == null ? 'ETB not known' : 'ETB ${_time.format(etb)}  ·  ${_left(etb)}',
              style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800, color: waiting ? const Color(0xFFB71C1C) : null)),
          const SizedBox(height: 4),
          Text([alarm.port, if (etb != null) _dayTime.format(etb)].where((s) => s.isNotEmpty).join('  ·  '),
              style: theme.textTheme.bodyLarge),
          const Divider(height: 24),
          Text('Jobs (${alarm.jobs.length})', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final job in alarm.jobs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(
                  flex: 5,
                  child: Text(job.jobNo.isEmpty ? 'Job ${job.saleOrderId}' : job.jobNo,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(flex: 3, child: Text(job.legName)),
                Expanded(flex: 5, child: Text(job.employeeName ?? '-', textAlign: TextAlign.end)),
              ]),
            ),
          if (alarm.people.isNotEmpty) ...[
            const Divider(height: 24),
            Text('Rang for', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final person in alarm.people)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(person.ackAt == null ? Icons.notifications_active : Icons.check_circle,
                      size: 18, color: person.ackAt == null ? Colors.orange : Colors.green),
                  const SizedBox(width: 8),
                  Expanded(child: Text(person.name.isEmpty ? 'Employee ${person.employeeId}' : person.name)),
                  Text(person.whyName, style: theme.textTheme.bodySmall),
                ]),
              ),
          ],
          const SizedBox(height: 16),
          if (alarm.myWhy != null)
            SizedBox(
              width: double.infinity,
              height: 56,
              child: waiting
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C)),
                      onPressed: saving ? null : onGotIt,
                      icon: const Icon(Icons.check),
                      label: const Text('I GOT IT', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    )
                  : Center(
                      child: Text('You pressed I got it at ${_time.format(alarm.myAckAt!)}',
                          style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w700)),
                    ),
            ),
        ]),
      ),
    );
  }
}
