import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/draw_analysis.dart';
import '../platform/video_frames.dart';

/// Кадр видео и скелет поверх него.
class FrameView extends StatefulWidget {
  const FrameView({super.key, required this.frame});
  final Frame frame;

  @override
  State<FrameView> createState() => _FrameViewState();
}

class _FrameViewState extends State<FrameView> {
  ui.Image? _image;
  Frame? _shown;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(FrameView old) {
    super.didUpdateWidget(old);
    if (old.frame != widget.frame) _decode();
  }

  void _decode() {
    final frame = widget.frame;
    ui.decodeImageFromPixels(
      frame.rgba,
      frame.width,
      frame.height,
      ui.PixelFormat.rgba8888,
      (image) {
        // Пока кадр готовился, могли выбрать другой.
        if (!mounted || frame != widget.frame) return image.dispose();
        setState(() {
          _image?.dispose();
          _image = image;
          _shown = frame;
        });
      },
    );
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: widget.frame.width / widget.frame.height,
    child: CustomPaint(painter: _FramePainter(_image, _shown?.pose)),
  );
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.image, this.pose);
  final ui.Image? image;
  final PoseSample? pose;

  static const _bones = [
    (11, 12), (11, 13), (13, 15), (12, 14), (14, 16), // плечи и руки
    (11, 23), (12, 24), (23, 24), // корпус
    (23, 25), (25, 27), (24, 26), (26, 28), // ноги
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null) return;
    final k = size.width / img.width;
    canvas.scale(k);
    canvas.drawImage(img, Offset.zero, Paint());
    final points = pose?.points ?? const [];
    if (points.length != 33) return;
    final line = Paint()
      ..color = Colors.tealAccent
      ..strokeWidth = 3 / k;
    for (final (a, b) in _bones) {
      final p = points[a], q = points[b];
      if (p.visibility < 0.5 || q.visibility < 0.5) continue;
      canvas.drawLine(Offset(p.x, p.y), Offset(q.x, q.y), line);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.image != image || old.pose != pose;
}
