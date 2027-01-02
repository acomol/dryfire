import 'dart:math';
import 'dart:typed_data';

/// Короткий звук в записи. [strength]: во сколько раз он громче фона.
class SoundHit {
  const SoundHit(this.ms, this.strength);
  final double ms, strength;
}

/// Длина одного отрезка, по которому меряется громкость.
const blockMs = 2;

/// Порог без настройки под оружие.
const defaultThreshold = 12.0;
const minThreshold = 4.0, maxThreshold = 100.0;

/// Переводит звук в громкость по отрезкам в 2 мс. Берётся разность соседних
/// отсчётов: она ослабляет гул и голос и оставляет резкие звуки.
class LevelMeter {
  LevelMeter(int sampleRate) : _block = max(1, sampleRate * blockMs ~/ 1000);

  final int _block;
  final List<double> levels = [];
  double _sum = 0, _last = 0;
  int _n = 0;

  void add(Int16List samples) {
    for (final s in samples) {
      final v = s / 32768, d = v - _last;
      _last = v;
      _sum += d * d;
      if (++_n == _block) {
        levels.add(sqrt(_sum / _block));
        _sum = 0;
        _n = 0;
      }
    }
  }
}

/// Все короткие звуки громче [minThreshold]. Порог оружия применяется позже,
/// поэтому его можно менять, не слушая заново.
///
/// Долгие звуки (голос, сигнал) отбрасываются. Затвор состоит из таких же
/// коротких ударов: по звуку он от щелчка не отличается.
List<SoundHit> findSounds(List<double> levels) {
  const around = 60 ~/ blockMs, history = 300 ~/ blockMs, gap = 10 ~/ blockMs;
  const quiet = 1e-4; // В полной тишине любой шорох казался бы громким.
  final hits = <SoundHit>[];
  for (var i = gap + 10; i < levels.length; i++) {
    final peak = levels[i];
    if (peak < quiet * minThreshold) continue;
    final from = max(0, i - around), to = min(levels.length, i + around + 1);
    var top = true;
    for (var j = from; j < to && top; j++) {
      top = j < i ? levels[j] < peak : levels[j] <= peak;
    }
    if (!top) continue;

    final before = levels.sublist(max(0, i - gap - history), i - gap)..sort();
    final floor = max(quiet, before[before.length ~/ 2]);
    final strength = peak / floor;
    if (strength < minThreshold) continue;

    // Через 30–60 мс от щелчка почти ничего не остаётся.
    final tail = levels.sublist(
      min(levels.length, i + 30 ~/ blockMs),
      min(levels.length, i + around),
    )..sort();
    if (tail.isNotEmpty && tail[tail.length ~/ 2] > peak * 0.35) continue;

    var start = i;
    while (start > 0 && i - start < gap && levels[start - 1] > peak * 0.3) {
      start--;
    }
    hits.add(SoundHit((start * blockMs).toDouble(), strength));
  }
  return hits;
}

/// Щелчок повтора: первый подходящий звук после выноса. Звук кобуры и
/// затвора до выноса так не засчитывается. Без выноса ответа нет.
double? findClick(
  List<SoundHit> hits, {
  required double threshold,
  required int? presentedMs,
}) {
  if (presentedMs == null) return null;
  // Вынос известен с точностью до пары кадров.
  const slack = 70;
  for (final h in hits) {
    if (h.strength >= threshold && h.ms >= presentedMs - slack) return h.ms;
  }
  return null;
}

/// Порог по нескольким пробным щелчкам: вдвое ниже самого тихого из них.
/// null: щелчок слишком тихий, надёжно его не услышать.
double? thresholdFor(List<double> clicks) {
  if (clicks.isEmpty) return null;
  final t = clicks.reduce(min) / 2;
  return t < minThreshold ? null : min(t, maxThreshold);
}
