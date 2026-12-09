import 'package:flutter/material.dart';
import 'package:maleva/core/bluetooth/view/Bluetooth_tab.dart';
import 'package:maleva/core/models/shared/barcode_print_model.dart';
import 'package:maleva/core/utils/auth_helper.dart';
import 'package:maleva/core/utils/printer_helper.dart';

/// The ⋮ menu at the right end of a dashboard's top bar: Bluetooth printer, Test print and Logout, which used to be
/// three icons each and pushed the bar wider than a phone, hiding the ☰ menu (owner 2026-12-04).
class AppBarMoreMenu extends StatelessWidget {
  final bool isTablet;
  final bool showBluetooth;
  final bool showTestPrint;

  const AppBarMoreMenu({
    super.key,
    required this.isTablet,
    this.showBluetooth = true,
    this.showTestPrint = true,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'More',
      icon: Icon(Icons.more_vert, color: Colors.white, size: isTablet ? 28 : 25),
      onSelected: (choice) async {
        switch (choice) {
          case 'bluetooth':
            Navigator.push(context, MaterialPageRoute(builder: (_) => const BluetoothPage()));
            break;
          case 'print':
            // the same sample label the old print icon sent, to check the printer
            await printdata([
              BarcodePrintModel("MALEVA", "SHIPNAME", "SHIPNAME", "B0005000", "2025-05-04", "WESTPORT", "WESTPORT", "(1/3)")
            ]);
            break;
          case 'logout':
            AuthHelper.logout(context);
            break;
        }
      },
      itemBuilder: (_) => [
        if (showBluetooth) _item('bluetooth', Icons.bluetooth_audio, 'Bluetooth printer'),
        if (showTestPrint) _item('print', Icons.print, 'Test print'),
        _item('logout', Icons.exit_to_app, 'Logout'),
      ],
    );
  }

  static PopupMenuItem<String> _item(String value, IconData icon, String text) => PopupMenuItem(
        value: value,
        child: ListTile(leading: Icon(icon), title: Text(text), contentPadding: EdgeInsets.zero),
      );
}
