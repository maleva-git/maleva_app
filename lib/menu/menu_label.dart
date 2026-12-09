/// The name a menu entry is shown under. The server's FormText stays the key (page rights, which screen
/// opens); only the text on screen differs (owner 2026-11-18: Vessel Planning is shown as Cargo Clearance).
String menuLabel(String formText) => _shownAs[formText] ?? formText;

const Map<String, String> _shownAs = {
  'Vessel Planning': 'Cargo Clearance',
};
