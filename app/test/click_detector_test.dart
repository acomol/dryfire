import 'dart:math';
import 'dart:typed_data';

import 'package:dryfire/core/click_detector.dart';
import 'package:flutter_test/flutter_test.dart';

const rate = 44100;

/// Искусственный звук: шум комнаты и события поверх него.
class Scene {
  Scene({double seconds = 3, double noise = 0.002, int seed = 1})
    : _v = Float64List((seconds * rate).round()),
      _r = Random(seed) {
    for (var i = 0; i < _v.length; i++) {
      _v[i] = (_r.nextDouble() * 2 - 1) * noise;
    }
  }
  final Float64List _v;
  final Random _r;

  /// Щелчок: шум, который гаснет за несколько миллисекунд.
  void click(int ms, double loud) {
    for (var i = 0; i < rate * 0.03; i++) {
      _v[ms * rate ~/ 1000 + i] +=
          (_r.nextDouble() * 2 - 1) * loud * exp(-i / (rate * 0.003));
    }
  }

  void tone(int ms, int length, double hz, double loud) {
    for (var i = 0; i < length * rate ~/ 1000; i++) {
      _v[ms * rate ~/ 1000 + i] += sin(2 * pi * hz * i / rate) * loud;
    }
  }

  List<SoundHit> hits({int chunk = 1000}) {
    final pcm = Int16List.fromList([
      for (final x in _v) (x.clamp(-1, 1) * 32767).round(),
    ]);
    final m = LevelMeter(rate);
    for (var i = 0; i < pcm.length; i += chunk) {
      m.add(Int16List.sublistView(pcm, i, min(i + chunk, pcm.length)));
    }
    return findSounds(m.levels);
  }
}

void main() {
  test('тишина и шум комнаты: щелчков нет', () {
    expect(Scene(noise: 0).hits(), isEmpty);
    for (var s = 0; s < 10; s++) {
      expect(Scene(seed: s, noise: 0.01).hits(), isEmpty);
    }
  });

  test('щелчок найден, ошибка не больше 4 мс', () {
    for (final loud in [0.05, 0.2, 0.8]) {
      for (var s = 0; s < 10; s++) {
        final hits = (Scene(seed: s)..click(1500, loud)).hits();
        expect(hits, hasLength(1), reason: 'громкость $loud');
        expect(hits.single.ms, closeTo(1500, 4));
      }
    }
  });

  test('размер порции звука не влияет на ответ', () {
    final a = (Scene()..click(1500, 0.2)).hits(chunk: 77);
    final b = (Scene()..click(1500, 0.2)).hits(chunk: 50000);
    expect(a.single.ms, b.single.ms);
  });

  test('долгие звуки не щелчок', () {
    expect((Scene()..tone(1000, 400, 2000, 0.3)).hits(), isEmpty);
    expect((Scene()..tone(1000, 700, 220, 0.5)).hits(), isEmpty);
  });

  test('два щелчка подряд различаются', () {
    final hits =
        (Scene()
              ..click(1000, 0.2)
              ..click(1250, 0.2))
            .hits();
    expect(hits.map((h) => h.ms.round()), [closeTo(1000, 4), closeTo(1250, 4)]);
  });

  test('звук кобуры до выноса не засчитан', () {
    final hits =
        (Scene()
              ..click(800, 0.6)
              ..click(1900, 0.2))
            .hits();
    expect(findClick(hits, threshold: 12, presentedMs: 1500), closeTo(1900, 4));
    expect(findClick(hits, threshold: 12, presentedMs: null), isNull);
    expect(findClick(hits, threshold: 12, presentedMs: 2200), isNull);
  });

  test('порог отсекает тихие звуки', () {
    final hits = (Scene()..click(1500, 0.03)).hits();
    expect(hits, isNotEmpty);
    expect(findClick(hits, threshold: 100, presentedMs: 1000), isNull);
  });

  test('порог по пробным щелчкам', () {
    expect(thresholdFor([40, 30, 50]), 15);
    expect(thresholdFor([40, 5]), isNull);
    expect(thresholdFor([]), isNull);
    expect(thresholdFor([900]), maxThreshold);
  });
}
