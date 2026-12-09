import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

/// The label's page for the print screen: 100 mm wide like the web label, 150 mm tall (a common label roll); the
/// printer's own dialog can fit it to A4 too.
const PdfPageFormat warehouseLabelFormat =
    PdfPageFormat(100 * PdfPageFormat.mm, 150 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm);

/// The PDF page itself: 100 mm wide, as tall as the label needs (owner 2026-11-26: with all the lines a fixed 150 mm
/// left the photo a thin cut strip). The print screen fits it to the paper chosen.
const PdfPageFormat warehouseLabelPage =
    PdfPageFormat(100 * PdfPageFormat.mm, double.infinity, marginAll: 6 * PdfPageFormat.mm);

/// The photo's height on the label: the whole photo shows inside it, never cut.
const double warehouseLabelPhotoHeight = 70 * PdfPageFormat.mm;

/// "6 PLT / 120 KG", as the web label's Cargo line; "-" when neither is given. Plain letters only: the PDF's built-in
/// font has no "·" or "—" (they printed as gaps, 2026-11-26).
String warehouseLabelCargo(WarehouseStockItem item) {
  final parts = [item.pieces, item.weight].map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  return parts.isEmpty ? '-' : parts.join(' / ');
}

/// The WR label as a PDF (owner 2026-11-26: print it from the phone): the running number big, then the port, job no,
/// offload vessel and loading vessel all as big as the port (owner 2026-11-26, instead of "For ship"), the QR code,
/// then customer, cargo, where stored and date in, the same as the web label. [photo] is optional.
Future<Uint8List> warehouseLabelPdf(WarehouseStockItem item, {Uint8List? qr, Uint8List? photo}) async {
  final doc = pw.Document(title: item.runningNo, author: 'Maleva');
  pw.Widget line(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.2 * PdfPageFormat.mm),
        child: pw.RichText(
          text: pw.TextSpan(style: const pw.TextStyle(fontSize: 11), children: [
            pw.TextSpan(text: '$label: ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.TextSpan(text: value.trim().isEmpty ? '-' : value.trim()),
          ]),
        ),
      );
  // a small caption with the value as big and bold as the port
  pw.Widget big(String caption, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.2 * PdfPageFormat.mm),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(caption, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
          pw.Text(value.trim().isEmpty ? '-' : value.trim(),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        ]),
      );
  doc.addPage(pw.Page(
    pageFormat: warehouseLabelPage,
    build: (context) => pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 2)),
      padding: const pw.EdgeInsets.all(4 * PdfPageFormat.mm),
      child: pw.Column(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              // one line always: a long number shrinks instead of breaking ("WR-2026-001" / "1")
              pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                alignment: pw.Alignment.centerLeft,
                child: pw.Text(item.runningNo, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
              ),
              pw.SizedBox(height: 2 * PdfPageFormat.mm),
              pw.Text(item.portName.isEmpty ? '-' : item.portName.toUpperCase(),
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            ]),
          ),
          if (qr != null)
            pw.Column(children: [
              pw.Image(pw.MemoryImage(qr), width: 30 * PdfPageFormat.mm, height: 30 * PdfPageFormat.mm),
              pw.Text('Scan for details', style: const pw.TextStyle(fontSize: 8)),
            ]),
        ]),
        pw.SizedBox(height: 2 * PdfPageFormat.mm),
        big('JOB NO', item.jobNoText),
        big('OFFLOAD VESSEL', item.fromShip),
        big('LOADING VESSEL', item.forShip),
        // the job's air waybill and BL copy numbers (owner 2026-11-26)
        line('AWB no', item.awbNo),
        line('BL no', item.blNo),
        pw.SizedBox(height: 1 * PdfPageFormat.mm),
        line('Customer', item.customerName),
        // who to call about the cargo, and who stocked it in (owner 2026-11-26)
        line('In charge (CS)', item.inCharge),
        line('Stock in by', item.stockInByLabel),
        line('Cargo', warehouseLabelCargo(item)),
        line('Stored', item.whereStored),
        line('Date in', item.dateIn),
        if (photo != null) ...[
          pw.SizedBox(height: 3 * PdfPageFormat.mm),
          // the whole photo, never cut (owner 2026-11-26)
          pw.Container(
            height: warehouseLabelPhotoHeight,
            alignment: pw.Alignment.center,
            child: pw.Image(pw.MemoryImage(photo), fit: pw.BoxFit.contain),
          ),
        ],
      ]),
    ),
  ));
  return doc.save();
}
