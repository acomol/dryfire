import 'package:material_ui/material_ui.dart';

import '../core/draw_analysis.dart';
import '../platform/video_frames.dart';
import 'frame_view.dart';
import 'rep_screen.dart';

/// В длинном видео нужно показать, где начинается повтор.
class PickMomentScreen extends StatefulWidget {
  const PickMomentScreen({super.key, required this.path, required this.hand});
  final String path;
  final Hand hand;

  @override
  State<PickMomentScreen> createState() => _PickMomentScreenState();
}

class _PickMomentScreenState extends State<PickMomentScreen> {
  List<int> _times = const [];
  Frame? _frame;
  String? _error;
  double _ms = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _times = await frameTimes(widget.path);
      await _show();
    } catch (e) {
      if (mounted) setState(() => _error = 'Видео не открылось: $e');
    }
  }

  Future<void> _show() async {
    final i = _times.indexWhere((t) => t >= _ms);
    try {
      final f = await readFrames(
        widget.path,
        _times,
        start: i < 0 ? _times.length - 1 : i,
      );
      if (mounted && f.isNotEmpty) setState(() => _frame = f.first);
    } catch (e) {
      if (mounted) setState(() => _error = 'Кадр не прочитан: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Где начинается повтор?')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _error != null
                    ? Text(_error!)
                    : _frame == null
                    ? const CircularProgressIndicator()
                    : FrameView(frame: _frame!),
              ),
            ),
            if (_frame != null) ...[
              Slider(
                value: _ms,
                max: _times.last.toDouble(),
                onChanged: (v) => setState(() => _ms = v),
                onChangeEnd: (_) => _show(),
              ),
              Text(
                'Начало: ${seconds(_ms.round())}. Выберите момент, когда вы '
                'ещё стоите спокойно. Разберём 5 секунд.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => RepScreen(
                      path: widget.path,
                      hand: widget.hand,
                      fromMs: _ms.round(),
                      lengthMs: 5000,
                    ),
                  ),
                ),
                child: const Text('Разобрать отсюда'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
