/// The days a leader screen shows, both included (owner 2026-11-03: Today / This week / This month / from - to).
enum RangePreset { today, week, month, lastMonth, custom }

class DayRange {
  const DayRange(this.from, this.to);

  final DateTime from;
  final DateTime to;

  String get fromText => ymd(from);
  String get toText => ymd(to);

  /// The preset's days, the week Monday to Sunday.
  factory DayRange.preset(RangePreset p, DateTime now) {
    final d = DateTime(now.year, now.month, now.day);
    switch (p) {
      case RangePreset.today:
        return DayRange(d, d);
      case RangePreset.week:
        final monday = d.subtract(Duration(days: d.weekday - 1));
        return DayRange(monday, monday.add(const Duration(days: 6)));
      case RangePreset.lastMonth:
        return DayRange(DateTime(d.year, d.month - 1, 1), DateTime(d.year, d.month, 0));
      case RangePreset.month:
      case RangePreset.custom:
        return DayRange(DateTime(d.year, d.month, 1), DateTime(d.year, d.month + 1, 0));
    }
  }

  /// Which preset these days are, else custom.
  RangePreset presetOn(DateTime now) {
    for (final p in [RangePreset.today, RangePreset.week, RangePreset.month, RangePreset.lastMonth]) {
      if (DayRange.preset(p, now) == this) return p;
    }
    return RangePreset.custom;
  }

  /// "04/11/2026" or "01/11/2026 – 15/11/2026".
  String get label => from == to ? dmy(from) : '${dmy(from)} – ${dmy(to)}';

  @override
  bool operator ==(Object other) => other is DayRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

String ymd(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
String dmy(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';
String hm(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
String _two(int n) => n.toString().padLeft(2, '0');
