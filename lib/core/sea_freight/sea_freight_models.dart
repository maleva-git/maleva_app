import 'package:maleva/core/utils/json_read.dart';

/// Sea freight FCL / LCL and containers (change sea-freight-fcl-lcl): the same Java fields the web uses
/// (`seaFreight` in the sale order edit answer and save).
class SeaFreightRules {
  SeaFreightRules._();

  static const fcl = 'FCL';
  static const lcl = 'LCL';
  static const sizes = [20, 40, 45];

  /// The same list as the backend (SeaFreightRules.TYPES).
  static const types = {
    'GP': 'GP · Dry',
    'HC': 'HC · High cube',
    'RF': 'RF · Reefer',
    'OT': 'OT · Open top',
    'FR': 'FR · Flat rack',
    'TK': 'TK · Tank',
  };

  static final _wellFormed = RegExp(r'^[A-Z]{4}\d{7}$');

  /// " csqu 305438-3 " -> "CSQU3054383".
  static String clean(String? raw) => (raw ?? '').toUpperCase().replaceAll(RegExp(r'[\s\-./]'), '');

  static bool wellFormed(String clean) => _wellFormed.hasMatch(clean);

  /// ISO 6346 check digit (letters A=10 .. Z=38, multiples of 11 skipped; weights 2^i).
  static bool checkDigitOk(String clean) {
    if (!wellFormed(clean)) return false;
    var sum = 0;
    for (var i = 0; i < 10; i++) {
      final c = clean.codeUnitAt(i);
      final value = c >= 65 ? _letterValue(c - 65) : c - 48;
      sum += value << i;
    }
    return sum % 11 % 10 == clean.codeUnitAt(10) - 48;
  }

  static int _letterValue(int index) {
    var n = 10;
    for (var i = 0; i <= index; i++) {
      if (n % 11 == 0) n++;
      if (i == index) return n;
      n++;
    }
    return n;
  }

  /// The message under a typed number: an error stops the save, a warning does not. Null = fine.
  static ({String? error, String? warning}) hint(String raw) {
    final no = clean(raw);
    if (no.isEmpty) return (error: 'Type the container no.', warning: null);
    if (!wellFormed(no)) return (error: '4 letters + 7 digits, like CSQU3054383', warning: null);
    if (!checkDigitOk(no)) return (error: null, warning: 'Last digit does not match — please check the number');
    return (error: null, warning: null);
  }
}

/// One container of an FCL job.
class SeaContainer {
  const SeaContainer({
    this.id,
    required this.containerNo,
    this.size,
    this.type,
    this.sealNo,
    this.packages,
    this.weightKg,
    this.cbm,
  });

  factory SeaContainer.fromJava(Map<String, dynamic> m) => SeaContainer(
        id: m['id'] == null ? null : JsonRead.integer(m['id']),
        containerNo: JsonRead.string(m['containerNo']),
        size: m['size'] == null ? null : JsonRead.integer(m['size']),
        type: _textOrNull(m['type']),
        sealNo: _textOrNull(m['sealNo']),
        packages: m['packages'] == null ? null : JsonRead.integer(m['packages']),
        weightKg: m['weightKg'] == null ? null : JsonRead.number(m['weightKg']),
        cbm: m['cbm'] == null ? null : JsonRead.number(m['cbm']),
      );

  /// The saved row's id (null = new row).
  final int? id;
  final String containerNo;
  final int? size;
  final String? type;
  final String? sealNo;
  final int? packages;
  final double? weightKg;
  final double? cbm;

  Map<String, dynamic> toJava() => {
        'id': id,
        'containerNo': SeaFreightRules.clean(containerNo),
        'size': size,
        'type': type,
        'sealNo': sealNo == null || sealNo!.trim().isEmpty ? null : sealNo!.trim().toUpperCase(),
        'packages': packages,
        'weightKg': weightKg,
        'cbm': cbm,
      };

  /// "40' HC · seal AB12 · 28.5 CBM".
  String get summary => [
        if (size != null || type != null) '${size != null ? "$size'" : ''} ${type ?? ''}'.trim(),
        if (sealNo != null && sealNo!.isNotEmpty) 'seal $sealNo',
        if (packages != null) '$packages pkgs',
        if (weightKg != null) '${_trim(weightKg!)} kg',
        if (cbm != null) '${_trim(cbm!)} CBM',
      ].join(' · ');

  static String _trim(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
}

String? _textOrNull(dynamic v) {
  final s = JsonRead.string(v).trim();
  return s.isEmpty ? null : s;
}

/// The block's values: '' (no choice yet), FCL with containers, or LCL with a CBM.
class SeaFreightDraft {
  const SeaFreightDraft({this.freightLoad = '', this.cbm = '', this.containers = const []});

  /// `seaFreight` of the edit answer ({ready, freightLoad, cbm, containers}).
  factory SeaFreightDraft.fromJava(Map<String, dynamic> m) => SeaFreightDraft(
        freightLoad: JsonRead.string(m['freightLoad']),
        cbm: m['cbm'] == null ? '' : JsonRead.string(m['cbm']),
        containers: JsonRead.listOfMaps(m['containers']).map(SeaContainer.fromJava).toList(),
      );

  final String freightLoad;
  final String cbm;
  final List<SeaContainer> containers;

  SeaFreightDraft copyWith({String? freightLoad, String? cbm, List<SeaContainer>? containers}) => SeaFreightDraft(
        freightLoad: freightLoad ?? this.freightLoad,
        cbm: cbm ?? this.cbm,
        containers: containers ?? this.containers,
      );

  /// Why the job cannot be saved yet (empty = fine). A new job must choose; an old job may stay empty.
  /// Once FCL or LCL is chosen, at least one container no. and the BL no. are must (owner 2026-12-04).
  List<String> problems({required bool isNewJob, required String blNo}) {
    if (freightLoad.isEmpty) return isNewJob ? ['Sea freight: choose FCL or LCL.'] : [];
    final out = <String>[];
    if (containers.isEmpty) out.add('Sea freight: type at least one container no.');
    if (blNo.trim().isEmpty) out.add('Sea freight: type the BL Copy no.');
    if (freightLoad == SeaFreightRules.lcl && cbm.trim().isNotEmpty) {
      final v = double.tryParse(cbm.trim());
      if (v == null || v < 0) out.add('Sea freight: CBM must be a number from 0.');
    }
    final seen = <String>{};
    for (var i = 0; i < containers.length; i++) {
      final no = SeaFreightRules.clean(containers[i].containerNo);
      final error = SeaFreightRules.hint(no).error;
      if (error != null) {
        out.add('Container ${i + 1}: $error');
      } else if (!seen.add(no)) {
        out.add('Container $no is typed twice on this job.');
      }
    }
    return out;
  }

  /// `seaFreight` for the sale order save: FCL and LCL both send their containers; only LCL sends a CBM.
  Map<String, dynamic> toJava() => {
        'freightLoad': freightLoad.isEmpty ? null : freightLoad,
        'cbm': freightLoad == SeaFreightRules.lcl ? double.tryParse(cbm.trim()) : null,
        'containers': freightLoad.isEmpty ? <dynamic>[] : containers.map((c) => c.toJava()).toList(),
      };
}

/// Which job types ask FCL / LCL (`GET /api/sale-orders/sea-freight/job-types`).
class SeaJobTypes {
  const SeaJobTypes({this.ready = false, this.modes = const {}});

  factory SeaJobTypes.fromJava(Map<String, dynamic> m) => SeaJobTypes(
        ready: JsonRead.boolean(m['ready']),
        modes: {
          for (final row in JsonRead.listOfMaps(m['jobTypes']))
            if (JsonRead.integer(row['jobTypeId']) > 0) JsonRead.integer(row['jobTypeId']): JsonRead.string(row['mode']),
        },
      );

  final bool ready;

  /// job type id -> IMPORT / EXPORT.
  final Map<int, String> modes;

  String? modeOf(int jobTypeId) => ready ? modes[jobTypeId] : null;
}
