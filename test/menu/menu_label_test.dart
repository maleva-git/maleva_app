import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/menu/menu_label.dart';

void main() {
  test('Vessel Planning is shown as Cargo Clearance; other entries keep their name', () {
    expect(menuLabel('Vessel Planning'), 'Cargo Clearance');
    expect(menuLabel('Planning'), 'Planning');
  });
}
