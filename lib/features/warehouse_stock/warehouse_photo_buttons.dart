import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// The two ways to add a warehouse photo, side by side and the same size (owner 2026-11-17): Take photo (camera) and
/// Upload photo (from the phone's gallery / files). Used on Stock In, Stock Out and Edit.
class WarehousePhotoButtons extends StatelessWidget {
  const WarehousePhotoButtons({
    super.key,
    required this.onPick,
    required this.enabled,
    required this.keyPrefix,
    this.big = false,
  });

  /// Called with [ImageSource.camera] or [ImageSource.gallery].
  final void Function(ImageSource source) onPick;
  final bool enabled;

  /// Test keys: '<prefix>-take-photo' and '<prefix>-upload-photo'.
  final String keyPrefix;

  /// Taller buttons (the main photo on Stock In).
  final bool big;

  @override
  Widget build(BuildContext context) {
    final height = big ? 84.0 : 56.0;
    final text = TextStyle(fontSize: big ? 17 : 15, fontWeight: FontWeight.w700);
    final icon = big ? 30.0 : 22.0;
    return Row(children: [
      Expanded(
        child: SizedBox(
          height: height,
          child: FilledButton.icon(
            key: Key('$keyPrefix-take-photo'),
            onPressed: enabled ? () => onPick(ImageSource.camera) : null,
            icon: Icon(Icons.photo_camera, size: icon),
            label: Text('Take photo', style: text),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: SizedBox(
          height: height,
          child: FilledButton.tonalIcon(
            key: Key('$keyPrefix-upload-photo'),
            onPressed: enabled ? () => onPick(ImageSource.gallery) : null,
            icon: Icon(Icons.upload_file, size: icon),
            label: Text('Upload photo', style: text),
          ),
        ),
      ),
    ]);
  }
}
