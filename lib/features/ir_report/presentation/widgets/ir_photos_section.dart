import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/files/file_links.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/core/theme/tokens.dart';

import '../form/bloc/ir_form_bloc.dart';
import 'ir_section_card.dart';

/// Photos of the incident (owner 2026-12-04): everyone who opens a report may add photos, the driver app
/// too. A new report keeps the picked photos and sends them right after it is saved; a saved report
/// uploads them at once (also when the rest of the form is read-only). Stored photos are not deleted
/// here; the office removes a wrong one on the web.
class IrPhotosSection extends StatelessWidget {
  const IrPhotosSection({super.key, required this.state, required this.enabled});

  final IrFormState state;

  /// False while the report is being saved.
  final bool enabled;

  static const _thumb = 84.0;

  @override
  Widget build(BuildContext context) {
    final busy = state.photoBusy;
    final hasAny = state.photos.isNotEmpty || state.pendingPhotos.isNotEmpty;
    return IrSectionCard(
      title: 'Photos',
      icon: Icons.photo_camera_outlined,
      children: [
        if (!hasAny)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              state.isNew
                  ? 'Add photos of the incident. They are sent when you save the report.'
                  : 'No photos yet.',
              style: AppTypography.bodyMedium(color: AppTokens.textSecondary),
            ),
          ),
        if (hasAny)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final photo in state.photos)
                  _Thumb(
                    image: NetworkImage(fileUrl(photo.path)),
                    size: _thumb,
                    onTap: () => _show(context, NetworkImage(fileUrl(photo.path))),
                  ),
                for (final path in state.pendingPhotos)
                  _Thumb(
                    image: FileImage(File(path)),
                    size: _thumb,
                    onTap: () => _show(context, FileImage(File(path))),
                    onRemove: enabled
                        ? () => context.read<IrFormBloc>().add(IrFormPhotoRemoved(path))
                        : null,
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: enabled && !busy ? () => _pick(context, ImageSource.camera) : null,
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Camera'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: enabled && !busy ? () => _pick(context, ImageSource.gallery) : null,
                icon: const Icon(Icons.photo_library_rounded),
                label: const Text('Gallery'),
              ),
            ),
          ],
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          ),
      ],
    );
  }

  Future<void> _pick(BuildContext context, ImageSource source) async {
    final bloc = context.read<IrFormBloc>();
    final picker = ImagePicker();
    try {
      final List<XFile> files;
      if (source == ImageSource.camera) {
        final shot = await picker.pickImage(source: source, imageQuality: 70, maxWidth: 1600);
        files = shot == null ? const [] : [shot];
      } else {
        files = await picker.pickMultiImage(imageQuality: 70, maxWidth: 1600);
      }
      if (files.isEmpty) return;
      bloc.add(IrFormPhotosPicked([for (final f in files) f.path]));
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the camera or gallery')),
        );
      }
    }
  }

  void _show(BuildContext context, ImageProvider image) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image(
                  image: image,
                  errorBuilder: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(40),
                    child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.image, required this.size, required this.onTap, this.onRemove});

  final ImageProvider image;
  final double size;
  final VoidCallback onTap;

  /// Only for a photo not uploaded yet.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image(
              image: image,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: size,
                height: size,
                color: AppTokens.surfacePage,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            right: -6,
            top: -6,
            child: GestureDetector(
              onTap: onRemove,
              child: const CircleAvatar(
                radius: 11,
                backgroundColor: Colors.black87,
                child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}
