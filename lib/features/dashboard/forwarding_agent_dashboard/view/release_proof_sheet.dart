import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/network/api_failure.dart';
import '../../../../core/rti/rti_api.dart';
import '../../../../core/theme/tokens.dart';

/// Owner 2026-11-03: the photo or PDF that proves a release no — taken with the camera, picked from photos, or a file
/// (PDF). Saved on the server in one folder per SMK no. Opens from the release no row; closes with the new file count.
Future<int?> showReleaseProofSheet(BuildContext context,
    {required int stopId, required StopJob job, required String label, bool fwJob = false, RtiApi? api}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTokens.surfaceCard,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => ReleaseProofSheet(stopId: stopId, job: job, label: label, fwJob: fwJob, api: api),
  );
}

class ReleaseProofSheet extends StatefulWidget {
  const ReleaseProofSheet({super.key, required this.stopId, required this.job, required this.label, this.fwJob = false, this.api});

  final int stopId;
  final StopJob job;
  final String label;
  final bool fwJob;
  final RtiApi? api;

  @override
  State<ReleaseProofSheet> createState() => _ReleaseProofSheetState();
}

class _ReleaseProofSheetState extends State<ReleaseProofSheet> {
  late final RtiApi _api = widget.api ?? GetIt.instance<RtiApi>();
  List<ReleaseProof>? _files;
  String? _error;
  bool _busy = false;

  static const _maxFiles = 10;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final files = await _api.releaseFiles(widget.stopId, widget.job.jobId, widget.job.leg, fwJob: widget.fwJob);
      if (mounted) setState(() => _files = files);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiFailure ? e.message : 'Could not load the files');
    }
  }

  Future<void> _upload(List<({String path, String name})> picked) async {
    if (picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      final files = await _api.addReleaseFiles(widget.stopId, widget.job.jobId, widget.job.leg, picked, fwJob: widget.fwJob);
      if (!mounted) return;
      setState(() => _files = files);
      _toast(picked.length == 1 ? 'Saved' : '${picked.length} files saved');
    } catch (e) {
      _toast(e is ApiFailure ? e.message : 'Could not save the file');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _camera() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 2400);
    if (x != null) await _upload([(path: x.path, name: x.name)]);
  }

  Future<void> _photos() async {
    final xs = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2400);
    await _upload([for (final x in xs) (path: x.path, name: x.name)]);
  }

  Future<void> _file() async {
    const types = XTypeGroup(
      label: 'PDF or photo',
      extensions: ['pdf', 'jpg', 'jpeg', 'png', 'heic'],
      mimeTypes: ['application/pdf', 'image/jpeg', 'image/png', 'image/heic'],
      uniformTypeIdentifiers: ['com.adobe.pdf', 'public.image'],
    );
    final xs = await openFiles(acceptedTypeGroups: const [types]);
    await _upload([for (final x in xs) (path: x.path, name: x.name)]);
  }

  Future<void> _remove(ReleaseProof f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this file?'),
        content: Text(f.fileName),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove', style: TextStyle(color: AppTokens.statusDanger))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final files = await _api.removeReleaseFile(widget.stopId, widget.job.jobId, widget.job.leg, f.path, fwJob: widget.fwJob);
      if (mounted) setState(() => _files = files);
    } catch (e) {
      _toast(e is ApiFailure ? e.message : 'Could not remove the file');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(ReleaseProof f) async {
    final ok = await launchUrl(Uri.parse(_api.fileUrl(f.path)), mode: LaunchMode.externalApplication);
    if (!ok) _toast('Could not open the file');
  }

  void _toast(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final files = _files;
    final full = (files?.length ?? 0) >= _maxFiles;
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {},
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppTokens.surfaceBorder, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Release proof', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTokens.textPrimary)),
                Text(widget.label, style: const TextStyle(fontSize: 13, color: AppTokens.textMuted, fontWeight: FontWeight.w600)),
              ]),
            ),
            IconButton(
              tooltip: 'Done',
              onPressed: _busy ? null : () => Navigator.pop(context, files?.length ?? widget.job.proofFiles),
              icon: const Icon(Icons.close),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _action(Icons.photo_camera_outlined, 'Camera', full || _busy ? null : _camera)),
            const SizedBox(width: 8),
            Expanded(child: _action(Icons.photo_library_outlined, 'Photos', full || _busy ? null : _photos)),
            const SizedBox(width: 8),
            Expanded(child: _action(Icons.attach_file, 'File / PDF', full || _busy ? null : _file)),
          ]),
          const SizedBox(height: 6),
          Text(full ? 'At most $_maxFiles files for one release no.' : 'Photo or PDF of the release. Kept in the SMK no folder.',
              style: const TextStyle(fontSize: 12, color: AppTokens.textMuted)),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(minHeight: 3, color: AppTokens.brandPrimary)),
          const SizedBox(height: 12),
          if (_error != null) Text(_error!, style: const TextStyle(color: AppTokens.statusDanger, fontWeight: FontWeight.w600)),
          if (files == null && _error == null)
            const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: AppTokens.brandPrimary))),
          if (files != null && files.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: AppTokens.surfacePage, borderRadius: BorderRadius.circular(12)),
              child: const Text('No file yet. Take a photo of the release or add the PDF.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppTokens.textMuted)),
            ),
          if (files != null && files.isNotEmpty)
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8),
                itemCount: files.length,
                itemBuilder: (_, i) => _tile(files[i]),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback? onTap) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTokens.brandPrimary,
          backgroundColor: AppTokens.brandLight,
          side: const BorderSide(color: AppTokens.brandLight),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 22),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _tile(ReleaseProof f) => Stack(children: [
        Positioned.fill(
          child: InkWell(
            onTap: () => _open(f),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppTokens.surfacePage,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTokens.surfaceBorder),
              ),
              child: f.isPdf
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.picture_as_pdf, size: 34, color: AppTokens.statusDanger),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(f.fileName, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10.5, color: AppTokens.textMuted)),
                      ),
                    ])
                  : Image.network(_api.fileUrl(f.path), fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_outlined, color: AppTokens.textMuted))),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: Material(
            color: AppTokens.surfaceCard,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _busy ? null : () => _remove(f),
              child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close, size: 16, color: AppTokens.statusDanger)),
            ),
          ),
        ),
      ]);
}
