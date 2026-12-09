import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maleva/core/theme/app_theme.dart';

/// A signature box (owner 2026-12-07, ws1-10): the person signs with a finger; [onChanged] gets the PNG after each
/// stroke, null after Clear. Same as the web's SignaturePad (black ink on white, sent as `signature.png`).
class WarehouseSignaturePad extends StatefulWidget {
  const WarehouseSignaturePad({super.key, required this.label, required this.onChanged, this.enabled = true});

  final String label;
  final ValueChanged<Uint8List?> onChanged;
  final bool enabled;

  @override
  State<WarehouseSignaturePad> createState() => _WarehouseSignaturePadState();
}

class _WarehouseSignaturePadState extends State<WarehouseSignaturePad> {
  static const double _height = 160;

  /// Strokes; each is the points of one finger-down to finger-up.
  final List<List<Offset>> _strokes = [];
  Size _size = Size.zero;

  bool get _signed => _strokes.any((s) => s.isNotEmpty);

  void _start(Offset p) => setState(() => _strokes.add([p]));

  void _move(Offset p) {
    if (_strokes.isEmpty) return;
    final inside = Offset(p.dx.clamp(0, _size.width), p.dy.clamp(0, _size.height));
    setState(() => _strokes.last.add(inside));
  }

  Future<void> _end() async {
    final png = await _png();
    if (mounted) widget.onChanged(png);
  }

  void _clear() {
    setState(_strokes.clear);
    widget.onChanged(null);
  }

  /// The strokes drawn on white at 2x, as PNG bytes.
  Future<Uint8List?> _png() async {
    if (!_signed || _size.isEmpty) return null;
    const scale = 2.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    canvas.drawRect(Offset.zero & _size, Paint()..color = Colors.white);
    _SignaturePainter.paintStrokes(canvas, _strokes);
    final image = await recorder.endRecording().toImage((_size.width * scale).ceil(), (_size.height * scale).ceil());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(widget.label, style: TextStyle(color: mc.muted, fontWeight: FontWeight.w600))),
        if (_signed)
          TextButton.icon(
            key: const Key('signature-clear'),
            onPressed: widget.enabled ? _clear : null,
            icon: const Icon(Icons.clear, size: 18),
            label: const Text('Clear'),
          ),
      ]),
      const SizedBox(height: 4),
      LayoutBuilder(builder: (context, box) {
        _size = Size(box.maxWidth, _height);
        return Container(
          height: _height,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black26),
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: RawGestureDetector(
              key: const Key('signature-pad'),
              // the pad takes the finger at once, so the page does not scroll while signing (an up-down stroke too)
              gestures: {
                if (widget.enabled)
                  _ImmediatePanRecognizer: GestureRecognizerFactoryWithHandlers<_ImmediatePanRecognizer>(
                    _ImmediatePanRecognizer.new,
                    (r) => r
                      ..dragStartBehavior = DragStartBehavior.down
                      ..onStart = ((d) => _start(d.localPosition))
                      ..onUpdate = ((d) => _move(d.localPosition))
                      ..onEnd = ((_) => _end()),
                  ),
              },
              child: CustomPaint(
                painter: _SignaturePainter(_strokes),
                child: _signed
                    ? const SizedBox.expand()
                    : const Center(child: Text('Sign here', style: TextStyle(color: Colors.black38))),
              ),
            ),
          ),
        );
      }),
    ]);
  }
}

/// A pan that wins the gesture arena on finger-down (so the page's scroll never takes a signature stroke).
class _ImmediatePanRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.strokes);

  final List<List<Offset>> strokes;

  static void paintStrokes(Canvas canvas, List<List<Offset>> strokes) {
    final ink = Paint()
      ..color = Colors.black
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length == 1) {
        canvas.drawCircle(s.first, 1.5, ink..style = PaintingStyle.fill);
        ink.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, ink);
    }
  }

  @override
  void paint(Canvas canvas, Size size) => paintStrokes(canvas, strokes);

  // the strokes list is changed in place, so always repaint after setState
  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
