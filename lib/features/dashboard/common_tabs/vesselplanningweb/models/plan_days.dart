/// A plan day as the web list and the report show it: "2026-11-18" -> "18/11/2026"; other text is left as it is.
String planDay(Object? value) {
  final text = '${value ?? ''}'.trim();
  final parts = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
  return parts == null ? text : '${parts[3]}/${parts[2]}/${parts[1]}';
}
