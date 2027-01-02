import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/click_detector.dart';
import '../core/firearm.dart';
import '../platform/firearm_store.dart';
import '../platform/listener.dart';

const _clicksNeeded = 3;

/// Настройка на щелчок оружия: три пробных щелчка, затем проверка 30 секунд.
class MicCheckScreen extends StatefulWidget {
  const MicCheckScreen({super.key, required this.firearm});
  final Firearm firearm;

  @override
  State<MicCheckScreen> createState() => _MicCheckScreenState();
}

enum _Mode { idle, click, check }

class _MicCheckScreenState extends State<MicCheckScreen>
    with WidgetsBindingObserver {
  final _mic = SoundListener();
  final _clicks = <double>[];
  List<SoundHit> _hits = const [];
  late double _threshold = widget.firearm.effectiveThreshold;
  _Mode _mode = _Mode.idle;
  Timer? _timer;
  int _leftMs = 0;
  double _level = 0;
  String? _note;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _mic.dispose();
    super.dispose();
  }

  /// После ухода из приложения проверка оружия нужна заново.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && mounted) {
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  Future<void> _listen(_Mode mode, int ms) async {
    setState(() {
      _mode = mode;
      _note = null;
      _leftMs = ms;
      if (mode == _Mode.check) _hits = const [];
    });
    try {
      if (!await _mic.start()) {
        return _finish('Нет разрешения на микрофон.');
      }
    } catch (_) {
      return _finish('Микрофон не открылся.');
    }
    if (!mounted) return;
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _leftMs -= 200;
      final levels = _mic.levels;
      final last = levels.sublist(max(0, levels.length - 100));
      setState(() {
        _level = last.isEmpty ? 0 : last.reduce(max);
        if (mode == _Mode.check) _hits = _sounds();
      });
      if (_leftMs <= 0) _stop();
    });
  }

  /// Первые полсекунды не считаются: там звук нажатия на экран.
  List<SoundHit> _sounds() => [
    for (final h in findSounds(_mic.levels))
      if (h.ms > 500) h,
  ];

  Future<void> _stop() async {
    _timer?.cancel();
    final mode = _mode;
    await _mic.stop();
    if (!mounted) return;
    if (mode != _Mode.click) return _finish(null);

    final s = _sounds().map((h) => h.strength);
    if (s.isEmpty) return _finish('Щелчка не слышно. Поднесите телефон ближе.');
    _clicks.add(s.reduce(max));
    if (_clicks.length < _clicksNeeded) return _finish(null);
    final t = thresholdFor(_clicks);
    _clicks.clear();
    if (t == null) {
      return _finish('Щелчок слишком тихий. Поднесите телефон ближе.');
    }
    _threshold = t;
    _finish('Чувствительность подобрана. Теперь проверьте её.');
  }

  void _finish(String? note) {
    if (!mounted) return;
    setState(() {
      _mode = _Mode.idle;
      _level = 0;
      _note = note;
    });
  }

  // Вправо: слышит более тихие звуки. Шкала логарифмическая.
  static final _range = log(maxThreshold / minThreshold);
  double get _slider => 1 - log(_threshold / minThreshold) / _range;
  set _slider(double v) => _threshold = minThreshold * exp((1 - v) * _range);

  @override
  Widget build(BuildContext context) {
    final idle = _mode == _Mode.idle;
    final count = _hits.where((h) => h.strength >= _threshold).length;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(widget.firearm.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Положите телефон туда, где он стоит на тренировке: сбоку, '
            'не на линии ствола.',
          ),
          const SizedBox(height: 16),
          Text('1. Подобрать по щелчку', style: title),
          const Text(
            'Взведите оружие заранее. Нажмите кнопку и за 4 секунды один раз '
            'нажмите на спуск. Нужно три щелчка.',
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: idle ? () => _listen(_Mode.click, 4000) : null,
            child: Text(
              _mode == _Mode.click
                  ? 'Слушаю'
                  : 'Щелчок ${_clicks.length + 1} из $_clicksNeeded',
            ),
          ),
          const SizedBox(height: 24),
          Text('2. Проверить за 30 секунд', style: title),
          const Text(
            'Щёлкните несколько раз и передёрните затвор. Сравните счётчик '
            'с числом щелчков.',
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: min(1, _level * 5)),
          const SizedBox(height: 8),
          Text('Услышано: $count', style: title),
          Slider(
            value: _slider.clamp(0, 1),
            onChanged: (v) => setState(() => _slider = v),
          ),
          const Text(
            'Левее: меньше лишних срабатываний. Правее: слышит тихие щелчки.',
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: switch (_mode) {
              _Mode.idle => () => _listen(_Mode.check, 30000),
              _Mode.check => _stop,
              _Mode.click => null,
            },
            child: Text(
              _mode == _Mode.check
                  ? 'Остановить, осталось ${(_leftMs / 1000).ceil()} с'
                  : 'Начать проверку',
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Затвор звучит похоже и тоже может засчитаться. В повторе '
            'приложение слушает щелчок только после выноса.',
          ),
          if (_note != null) ...[
            const SizedBox(height: 16),
            Text(_note!, style: title),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: idle
                ? () async {
                    await firearmStore.setThreshold(widget.firearm, _threshold);
                    if (context.mounted) Navigator.pop(context);
                  }
                : null,
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }
}
