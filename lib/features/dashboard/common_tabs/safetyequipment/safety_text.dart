import 'package:maleva/core/safety/safety_equipment_api.dart';

/// Safety equipment form rules for the driver app (form F-ICOP-01, owner 2026-11-06). The server checks the same
/// (Java `SafetyEquipmentRules`); here the driver is told before sending. Pure (tested).

/// Why the form cannot be sent yet, or null when it can: every item needs units, a photo when units are above 0,
/// and the declarations ticked.
String? safetyFormProblem(List<SafetyAnswer> answers, {required bool declarations, required SafetyText t}) {
  for (final a in answers) {
    final name = safetyShortName(a.item.itemName);
    final units = a.units;
    if (units == null) return t.typeUnits(name);
    if (units < 0 || units > 999) return t.unitsRange(name);
    if (units > 0 && a.photo == null) return t.takePhotoOf(name);
    if (a.serialNo.trim().length > 100) return t.serialTooLong(name);
  }
  if (!declarations) return t.tickDeclarations;
  return null;
}

/// Fewer units than expected (an item with no expected number is never short).
bool safetyIsShort(SafetyItem item, int? units) {
  final expected = item.expectedQty;
  return expected != null && expected > 0 && (units == null || units < expected);
}

/// "Kon Keselamatan (Safety Cone)" → "Kon Keselamatan".
String safetyShortName(String itemName) {
  final at = itemName.indexOf(' (');
  return at > 0 ? itemName.substring(0, at) : itemName;
}

/// The words of the safety tab in English or Bahasa Malaysia (the driver's choice from the Today tab).
class SafetyText {
  const SafetyText(this.malay);

  final bool malay;

  String get title => malay ? 'Peralatan Keselamatan' : 'Safety Equipment';
  String get newForm => malay ? 'BORANG BARU' : 'NEW FORM';
  String get myForms => malay ? 'Borang saya' : 'My forms';
  String get noForms => malay ? 'Belum ada borang. Tekan BORANG BARU.' : 'No form yet. Tap NEW FORM.';
  String get guide => malay
      ? 'Untuk setiap barang: ambil gambar, tulis berapa unit, dan nombor siri (S/N) jika ada. Tulis 0 jika tiada.'
      : 'For each item: take a photo, type how many units, and the serial number (S/N) if it has one. Type 0 if you do not have it.';
  String get units => malay ? 'Unit' : 'Units';
  String get serial => malay ? 'No. siri (S/N) jika ada' : 'Serial no (S/N) if any';
  String get takePhoto => malay ? 'AMBIL GAMBAR' : 'TAKE PHOTO';
  String get retake => malay ? 'Ambil semula' : 'Take again';
  String get gallery => malay ? 'Galeri' : 'Gallery';
  String expected(String text) => malay ? 'Sepatutnya: $text' : 'Expected: $text';
  String get declarationsTitle => malay ? 'Saya dengan ini:' : 'I hereby:';
  List<String> get declarations => malay
      ? const [
          'Mengesahkan semua peralatan keselamatan yang disenaraikan telah diterima dalam keadaan baik.',
          'Bersetuju menjaga, menggunakan dan memastikan peralatan sentiasa selamat dan boleh digunakan.',
          'Bertanggungjawab melaporkan sebarang kehilangan, kerosakan atau kekurangan dengan segera kepada Admin Maintenance.',
          'Bersetuju bahawa kecuaian yang menyebabkan kehilangan atau kerosakan boleh dikenakan tindakan oleh syarikat.',
          'Bersetuju membuat gantirugi penuh/sebahagian berdasarkan nilai semasa peralatan yang hilang atau rosak.',
          'Memberi kebenaran kepada syarikat membuat potongan gaji atau tuntutan bayaran bagi kos gantirugi, tertakluk kepada polisi syarikat dan undang-undang.',
        ]
      : const [
          'Confirm that all the safety equipment listed was received in good condition.',
          'Agree to look after and use the equipment and keep it safe and usable.',
          'Will report any loss, damage or shortage at once to Admin Maintenance.',
          'Agree that carelessness causing loss or damage may lead to company action.',
          'Agree to pay full or part compensation at the current value of lost or damaged equipment.',
          'Allow the company to deduct salary or claim payment for that compensation, subject to company policy and the law.',
        ];
  String get agree => malay ? 'Saya setuju dengan semua di atas' : 'I agree to all of the above';
  String get send => malay ? 'HANTAR' : 'SUBMIT';
  String get sending => malay ? 'Menghantar…' : 'Sending…';
  String get confirmTitle => malay ? 'Hantar borang?' : 'Submit the form?';
  String get confirmBody => malay
      ? 'Selepas dihantar, borang TIDAK boleh diubah. Semak semua gambar, unit dan nombor siri.'
      : 'Once sent, the form CANNOT be changed. Check every photo, unit and serial number.';
  String get yesSend => malay ? 'Ya, hantar' : 'Yes, submit';
  String get cancel => malay ? 'Batal' : 'Cancel';
  String get sent => malay ? 'Borang dihantar' : 'Form sent';
  String get locked => malay ? 'Borang ini sudah dihantar dan tidak boleh diubah.' : 'This form is sent and cannot be changed.';
  String status(String s) => switch (s) {
        'CONFIRMED' => malay ? 'Disahkan' : 'Confirmed',
        'REDO' => malay ? 'Sila hantar semula' : 'Please send again',
        _ => malay ? 'Menunggu semakan' : 'Waiting for check',
      };
  String shortCount(int n) => malay ? '$n kurang' : '$n short';
  String unitCount(int n) => malay ? '$n unit' : '$n unit(s)';
  String typeUnits(String name) => malay ? '$name: tulis berapa unit (0 jika tiada).' : '$name: type how many units (0 if none).';
  String unitsRange(String name) => malay ? '$name: unit mesti 0 hingga 999.' : '$name: units must be 0 to 999.';
  String takePhotoOf(String name) => malay ? '$name: ambil gambar.' : '$name: take a photo.';
  String serialTooLong(String name) => malay ? '$name: nombor siri terlalu panjang.' : '$name: serial number is too long.';
  String get tickDeclarations => malay ? 'Sila tanda "Saya setuju" dahulu.' : 'Please tick "I agree" first.';
}
