import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/click_detector.dart';
import '../core/draw_analysis.dart';
import '../platform/firearm_store.dart';
import '../platform/rep_store.dart';
import '../platform/video_frames.dart';
import '../platform/voice.dart';
import 'frame_view.dart';

/// Разбор повтора: кадры со скелетом, фазы и одна подсказка.
class RepScreen extends StatefulWidget {
  const RepScreen({
    super.key,
    required this.path,
    required this.hand,
    this.fromMs = 0,
    this.lengthMs = 6000,
    this.saved = false,
    this.speak = false,
  });

  final String path;
  final Hand hand;
  final int fromMs, lengthMs;

  /// Повтор записан приложением: его можно удалить, правки сохраняются.
  final bool saved;
  final bool speak;

  @override
  State<RepScreen> createState() => _RepScreenState();
}

class _RepScreenState extends State<RepScreen> {
  List<Frame> _frames = const [];
  List<SoundHit> _sounds = const [];
  DrawResult? _result;
  String? _error;
  double _progress = 0;
  int _index = 0;
  Timer? _player;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _player?.cancel();
    voice.stop();
    super.dispose();
  }

  Future<void> _run() async {
    try {
      final frames = await analyzeVideo(
        widget.path,
        fromMs: widget.fromMs,
        lengthMs: widget.lengthMs,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (frames.isEmpty) throw StateError('кадров нет');
      try {
        _sounds = await videoSounds(
          widget.path,
          fromMs: widget.fromMs,
          lengthMs: widget.lengthMs,
        );
      } catch (_) {
        // Без звука разбор движения всё равно полезен.
      }
      final old = widget.saved ? await repStore.result(widget.path) : null;
      final result =
          old ??
          _withSound(
            analyzeDraw([for (final f in frames) f.pose!], hand: widget.hand),
          );
      if (widget.saved && old == null) {
        await repStore.saveResult(widget.path, result);
      }
      if (!mounted) return;
      setState(() {
        _frames = frames;
        _result = result;
      });
      if (widget.speak) await voice.say(_summary(result));
    } catch (e) {
      if (mounted) setState(() => _error = 'Разбор не удался: $e');
    }
  }

  DrawResult _withSound(DrawResult r) => r.withClick(
    findClick(
      _sounds,
      threshold: firearmStore.threshold,
      presentedMs: r.phases[Phase.presented],
    )?.round(),
  );

  String _summary(DrawResult r) {
    final total = r.totalMs, click = r.toClickMs;
    return [
      if (total != null) 'От начала движения до выноса ${seconds(total)}.',
      if (click != null) 'До щелчка ${seconds(click)}.',
      adviceFor(r),
    ].join(' ');
  }

  void _play() {
    if (_player != null) return _stop();
    // В четыре раза медленнее, чем было.
    final span = _frames.last.ms - _frames.first.ms;
    final gap = (span * 4 / _frames.length).round().clamp(16, 1000);
    if (_index >= _frames.length - 1) _index = 0;
    setState(() {
      _player = Timer.periodic(Duration(milliseconds: gap), (_) {
        if (_index >= _frames.length - 1) return _stop();
        setState(() => _index++);
      });
    });
  }

  void _stop() {
    _player?.cancel();
    setState(() => _player = null);
  }

  void _goTo(int ms) {
    final i = _frames.indexWhere((f) => f.ms >= ms);
    if (i >= 0) setState(() => _index = i);
  }

  Future<void> _fix(Phase phase) async {
    final ms = _frames[_index].ms;
    var fixed = _result!.withPhase(phase, ms);
    // Щелчок ищется после выноса: сдвинули вынос, ищем заново.
    if (phase == Phase.presented &&
        (fixed.clickMs == null || fixed.clickMs! < ms)) {
      fixed = _withSound(fixed);
    }
    await _keep(fixed);
  }

  Future<void> _keep(DrawResult fixed) async {
    setState(() => _result = fixed);
    if (widget.saved) await repStore.saveResult(widget.path, fixed);
  }

  Future<void> _delete() async {
    await repStore.delete(widget.path);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Разбор повтора'),
      actions: [
        if (widget.saved)
          IconButton(
            tooltip: 'Удалить повтор',
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
          ),
      ],
    ),
    body: SafeArea(
      child: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            )
          : _result == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    value: _progress == 0 ? null : _progress,
                  ),
                  const SizedBox(height: 16),
                  const Text('Разбираю движение'),
                ],
              ),
            )
          : _body(context, _result!),
    ),
  );

  Widget _body(BuildContext context, DrawResult r) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.45,
        ),
        child: Center(child: FrameView(frame: _frames[_index])),
      ),
      Row(
        children: [
          IconButton(
            tooltip: 'Замедленно',
            onPressed: _play,
            icon: Icon(_player == null ? Icons.play_arrow : Icons.pause),
          ),
          Expanded(
            child: Slider(
              value: _index.toDouble(),
              max: (_frames.length - 1).toDouble(),
              onChanged: (v) => setState(() => _index = v.round()),
            ),
          ),
          Text(seconds(_frames[_index].ms - _frames.first.ms)),
        ],
      ),
      const SizedBox(height: 8),
      Text(_summary(r), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      for (final p in Phase.values)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(p.title),
          subtitle: Text(
            r.phases[p] == null
                ? 'не найдено'
                : seconds(r.phases[p]! - _frames.first.ms),
          ),
          onTap: r.phases[p] == null ? null : () => _goTo(r.phases[p]!),
          trailing: TextButton(
            onPressed: () => _fix(p),
            child: const Text('Это здесь'),
          ),
        ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Щелчок'),
        subtitle: Text(
          r.clickMs == null
              ? 'не услышан'
              : seconds(r.clickMs! - _frames.first.ms),
        ),
        onTap: r.clickMs == null ? null : () => _goTo(r.clickMs!),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (r.clickMs != null)
              IconButton(
                tooltip: 'Это не щелчок',
                onPressed: () => _keep(r.withClick(null)),
                icon: const Icon(Icons.close),
              ),
            TextButton(
              onPressed: () => _keep(r.withClick(_frames[_index].ms)),
              child: const Text('Это здесь'),
            ),
          ],
        ),
      ),
      const Text(
        'Если фаза отмечена неверно, найдите нужный кадр и нажмите '
        '«Это здесь».',
      ),
    ],
  );
}
