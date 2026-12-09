import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/ui/premium.dart';

import '../purchase_request_text.dart';

/// Where a purchase request document comes from.
enum PurchaseFileSource { camera, gallery, pdf }

const _pdfOrPhoto = XTypeGroup(
  label: 'PDF or photo',
  extensions: ['pdf', 'jpg', 'jpeg', 'png'],
  mimeTypes: ['application/pdf', 'image/jpeg', 'image/png'],
  uniformTypeIdentifiers: ['com.adobe.pdf', 'public.jpeg', 'public.png'],
);

/// Picks from one source: a camera photo, gallery photos, or PDF / photo files from the phone. Empty when the person
/// backs out. A picker error is thrown as it is, for the caller to show.
Future<List<File>> pickPurchaseFiles(PurchaseFileSource source) async {
  switch (source) {
    case PurchaseFileSource.camera:
      final photo = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 75, maxWidth: 1800);
      return [if (photo != null) File(photo.path)];
    case PurchaseFileSource.gallery:
      final photos = await ImagePicker().pickMultiImage(imageQuality: 75, maxWidth: 1800);
      return [for (final photo in photos) File(photo.path)];
    case PurchaseFileSource.pdf:
      final files = await openFiles(acceptedTypeGroups: const [_pdfOrPhoto]);
      return [for (final file in files) File(file.path)];
  }
}

/// Asks "camera, gallery or PDF?" in a bottom sheet, then picks. Empty when nothing was chosen.
Future<List<File>> askAndPickPurchaseFiles(BuildContext context) async {
  final source = await showModalBottomSheet<PurchaseFileSource>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, PurchaseFileSource.camera)),
        ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, PurchaseFileSource.gallery)),
        ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined, color: Px.red),
            title: const Text('Choose a PDF file'),
            onTap: () => Navigator.pop(ctx, PurchaseFileSource.pdf)),
      ]),
    ),
  );
  if (source == null) return const [];
  return pickPurchaseFiles(source);
}

/// A picked file before it is sent: the photo itself, or a PDF tile with its name.
class PurchaseFilePreview extends StatelessWidget {
  const PurchaseFilePreview({required this.file, this.size = 84, super.key});

  final File file;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (purchaseFileIsImage(file.path)) {
      return Image.file(file, width: size, height: size, fit: BoxFit.cover);
    }
    return Container(
      width: size,
      height: size,
      color: Px.redSoft,
      padding: const EdgeInsets.all(4),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.picture_as_pdf_outlined, color: Px.red, size: 28),
        const SizedBox(height: 2),
        Text(purchaseFileName(file.path), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Px.t(9, color: Px.red, weight: FontWeight.w600)),
      ]),
    );
  }
}
