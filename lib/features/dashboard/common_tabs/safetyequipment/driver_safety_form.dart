import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/safety/safety_equipment_api.dart';
import 'package:maleva/core/ui/premium.dart';

import 'safety_text.dart';

/// The safety equipment form (F-ICOP-01): per item a photo, units and serial number, the six declarations, then SUBMIT.
/// Answers `true` when the form was sent. Once sent it is locked (owner 2026-11-06).
class DriverSafetyForm extends StatefulWidget {
  const DriverSafetyForm({required this.text, super.key});

  final SafetyText text;

  @override
  State<DriverSafetyForm> createState() => _DriverSafetyFormState();
}

class _DriverSafetyFormState extends State<DriverSafetyForm> {
  SafetyText get _t => widget.text;
  List<SafetyAnswer> _answers = const [];
  bool _loading = true;
  bool _sending = false;
  bool _agree = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await sl<SafetyEquipmentApi>().items();
      if (mounted) setState(() => _answers = [for (final i in items) SafetyAnswer(i)]);
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _photo(SafetyAnswer a, ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, imageQuality: 70, maxWidth: 1600);
      if (picked != null && mounted) {
        setState(() {
          a.photo = File(picked.path);
          _problem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    }
  }

  Future<void> _submit() async {
    final problem = safetyFormProblem(_answers, declarations: _agree, t: _t);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t.confirmTitle),
        content: Text(_t.confirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t.yesSend)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _sending = true;
      _problem = null;
    });
    try {
      await sl<SafetyEquipmentApi>().submit(_answers, declarationsAccepted: _agree);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Px.page,
      appBar: AppBar(title: Text(_t.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
              children: [
                Text(_t.guide, style: Px.t(13, color: Px.sub)),
                const SizedBox(height: 10),
                for (final a in _answers) _itemCard(a),
                const SizedBox(height: 8),
                _declarations(),
                if (_problem != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_problem!, style: Px.t(14, color: Px.red, weight: FontWeight.w700)),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Px.brand),
                    onPressed: _sending || _answers.isEmpty ? null : _submit,
                    child: Text(_sending ? _t.sending : _t.send,
                        style: Px.t(16, weight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _itemCard(SafetyAnswer a) {
    final short = a.units != null && safetyIsShort(a.item, a.units);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Px.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: short ? Px.red : Px.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${a.item.sortNo}. ${a.item.itemName}', style: Px.t(15, weight: FontWeight.w700)),
        if (a.item.expectedText != null) Text(_t.expected(a.item.expectedText!), style: Px.small),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _photoBox(a),
          const SizedBox(width: 10),
          Expanded(
            child: Column(children: [
              TextFormField(
                initialValue: a.units?.toString() ?? '',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                decoration: InputDecoration(labelText: _t.units, isDense: true, border: const OutlineInputBorder()),
                onChanged: (v) => setState(() => a.units = int.tryParse(v)),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: a.serialNo,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [LengthLimitingTextInputFormatter(100)],
                decoration: InputDecoration(labelText: _t.serial, isDense: true, border: const OutlineInputBorder()),
                onChanged: (v) => a.serialNo = v,
              ),
            ]),
          ),
        ]),
      ]),
    );
  }

  Widget _photoBox(SafetyAnswer a) {
    final photo = a.photo;
    return SizedBox(
      width: 110,
      child: Column(children: [
        InkWell(
          onTap: () => _photo(a, ImageSource.camera),
          child: Container(
            width: 110,
            height: 90,
            decoration: BoxDecoration(
              color: Px.soft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Px.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: photo == null
                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.photo_camera_outlined, color: Px.brand),
                    Text(_t.takePhoto, style: Px.t(10, weight: FontWeight.w700, color: Px.brand)),
                  ])
                : Image.file(photo, fit: BoxFit.cover),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: () => _photo(a, ImageSource.gallery),
          child: Text(photo == null ? _t.gallery : _t.retake, style: Px.t(11, color: Px.blue)),
        ),
      ]),
    );
  }

  Widget _declarations() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: Px.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_t.declarationsTitle, style: Px.t(14, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        for (var i = 0; i < _t.declarations.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('${i + 1}. ${_t.declarations[i]}', style: Px.t(12.5, color: Px.sub)),
          ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _agree,
          onChanged: (v) => setState(() => _agree = v ?? false),
          title: Text(_t.agree, style: Px.t(14, weight: FontWeight.w700)),
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ]),
    );
  }
}
