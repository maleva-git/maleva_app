import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';

import 'warehouse_photo_buttons.dart';
import 'warehouse_stock_form.dart';
import 'warehouse_stock_parts.dart';

/// Every photo of a WR (owner 2026-11-27: more than one photo): the main one first, then the extra ones; tap one to
/// see it large. Take / Upload adds more (10 in all); the WR comes back with the new photo list.
class WarehousePhotoGallery extends StatefulWidget {
  const WarehousePhotoGallery({
    super.key,
    required this.item,
    required this.api,
    required this.pickPhoto,
    this.pickPhotos,
    required this.onChanged,
    this.readOnly = false,
  });

  final WarehouseStockItem item;
  final WarehouseStockApi api;
  final WarehousePhotoPicker pickPhoto;
  final WarehouseManyPhotoPicker? pickPhotos;

  /// Called with the WR after photos were added.
  final ValueChanged<WarehouseStockItem> onChanged;

  /// Cancelled WRs take no new photos.
  final bool readOnly;

  @override
  State<WarehousePhotoGallery> createState() => _WarehousePhotoGalleryState();
}

class _WarehousePhotoGalleryState extends State<WarehousePhotoGallery> {
  bool _busy = false;
  String? _message;

  Future<void> _add(ImageSource source) async {
    final room = warehouseMaxPhotos - widget.item.photoCount;
    if (room <= 0) return;
    try {
      final many = source == ImageSource.gallery ? warehouseManyPickerFor(widget.pickPhoto, widget.pickPhotos) : null;
      final List<File> files = many != null
          ? await many(room)
          : [if (await widget.pickPhoto(source) case final File f) f];
      if (files.isEmpty || !mounted) return;
      setState(() {
        _busy = true;
        _message = null;
      });
      final result = await widget.api.addPhotos(widget.item.id, files.take(room).toList());
      if (!mounted) return;
      setState(() => _message = 'Photos added.');
      widget.onChanged(result.item);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse add photos');
      if (mounted) setState(() => _message = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(Future<Uint8List> Function() load) => showDialog<void>(
        context: context,
        builder: (context) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(child: WarehouseImage(load: load, fit: BoxFit.contain)),
              ),
            ),
            Positioned(
              right: 12,
              top: 12,
              child: SafeArea(
                child: IconButton.filled(
                  key: const Key('ws-photo-close'),
                  style: IconButton.styleFrom(backgroundColor: Colors.white),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.black),
                ),
              ),
            ),
          ]),
        ),
      );

  Widget _thumb(String key, Future<Uint8List> Function() load, {bool main = false}) => Stack(children: [
        InkWell(
          key: ValueKey(key),
          onTap: () => _open(load),
          borderRadius: BorderRadius.circular(10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: WarehouseImage(load: load, width: 96, height: 96, fit: BoxFit.cover, cacheWidth: 300),
          ),
        ),
        if (main)
          Positioned(
            left: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(color: const Color(0xFF2563EB), borderRadius: BorderRadius.circular(4)),
              child: const Text('Main', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final room = warehouseMaxPhotos - item.photoCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (item.photoCount > 0)
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (item.hasPhoto) _thumb('ws-gallery-main', () => widget.api.photo(item.id), main: true),
          for (final photoId in item.photos)
            _thumb('ws-gallery-$photoId', () => widget.api.extraPhoto(item.id, photoId)),
        ]),
      const SizedBox(height: 6),
      Text('${item.photoCount} of $warehouseMaxPhotos photos', key: const Key('ws-gallery-count'),
          style: const TextStyle(fontSize: 12, color: Colors.black54)),
      if (!widget.readOnly && room > 0) ...[
        const SizedBox(height: 8),
        if (_busy)
          const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator()))
        else
          WarehousePhotoButtons(keyPrefix: 'ws-gallery', enabled: !_busy, onPick: _add),
      ],
      if (_message != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_message!, key: const Key('ws-gallery-message'), style: const TextStyle(fontSize: 12)),
        ),
    ]);
  }
}
