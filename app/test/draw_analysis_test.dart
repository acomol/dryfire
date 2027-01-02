import 'dart:math';

import 'package:dryfire/core/draw_analysis.dart';
import 'package:flutter_test/flutter_test.dart';

typedef P = (double, double);

/// Искусственный человек сбоку: туловище 0,3, плечо (0,5; 0,3), бедро (0,5; 0,6).
/// [path] и [support]: время в мс и положение кисти, между ними прямая.
List<PoseSample> person(
  Map<int, P> path, {
  Map<int, P>? support,
  bool right = true,
  double visibility = 1,
  double noise = 0,
  int fps = 30,
}) {
  final rnd = Random(1);
  P at(Map<int, P> keys, double ms) {
    final t = keys.keys.toList()..sort();
    if (ms <= t.first) return keys[t.first]!;
    for (var i = 1; i < t.length; i++) {
      if (ms <= t[i]) {
        final k = (ms - t[i - 1]) / (t[i] - t[i - 1]);
        final a = keys[t[i - 1]]!, b = keys[t[i]]!;
        return (a.$1 + (b.$1 - a.$1) * k, a.$2 + (b.$2 - a.$2) * k);
      }
    }
    return keys[t.last]!;
  }

  final end = path.keys.reduce(max);
  return [
    for (var ms = 0.0; ms <= end; ms += 1000 / fps)
      () {
        final pts = List.filled(33, const BodyPoint(0.5, 0.5, 1));
        double n() => (rnd.nextDouble() - 0.5) * noise;
        void put(int i, P p, [double v = 1]) =>
            pts[i] = BodyPoint(p.$1 + n(), p.$2 + n(), v);
        put(11, (0.5, 0.3));
        put(12, (0.5, 0.3));
        put(23, (0.5, 0.6));
        put(24, (0.5, 0.6));
        put(right ? 16 : 15, at(path, ms), visibility);
        put(right ? 15 : 16, at(support ?? path, ms));
        return PoseSample(ms.round(), pts);
      }(),
  ];
}

const rest = (0.5, 0.75), holster = (0.5, 0.58);
const chest = (0.55, 0.4), out = (0.85, 0.32);

/// Покой до 500, у кобуры 800, хват до 1000, вынос 1500.
const draw = {
  0: rest,
  500: rest,
  800: holster,
  1000: holster,
  1250: chest,
  1500: out,
  2500: out,
};

void main() {
  void near(int? actual, int expected) =>
      expect(actual, closeTo(expected, 110));

  for (final right in [true, false]) {
    test('находит все фазы, ${right ? 'правая' : 'левая'} рука', () {
      final r = analyzeDraw(
        person(draw, right: right, noise: 0.008),
        hand: right ? Hand.right : Hand.left,
      );
      expect(r.isComplete, isTrue);
      near(r.phases[Phase.start], 500);
      near(r.phases[Phase.holster], 800);
      near(r.phases[Phase.pull], 1000);
      near(r.phases[Phase.presented], 1500);
    });
  }

  test('человек смотрит влево: фазы те же', () {
    final mirrored = [
      for (final s in person(draw))
        PoseSample(s.ms, [
          for (final p in s.points) BodyPoint(1 - p.x, p.y, p.visibility),
        ]),
    ];
    expect(analyzeDraw(mirrored, hand: Hand.right).isComplete, isTrue);
  });

  test('рука прошла мимо кобуры: фаза не выдумывается', () {
    final r = analyzeDraw(
      person(const {0: (0.8, 0.75), 500: (0.8, 0.75), 1000: out, 2000: out}),
      hand: Hand.right,
    );
    expect(r.phases.containsKey(Phase.holster), isFalse);
    expect(r.isComplete, isFalse);
    expect(r.totalMs, isNull);
    expect(adviceFor(r), contains('без оценки'));
  });

  test('выноса не было', () {
    final r = analyzeDraw(
      person(const {0: rest, 500: rest, 800: holster, 1500: holster}),
      hand: Hand.right,
    );
    expect(r.phases.containsKey(Phase.presented), isFalse);
    expect(r.isComplete, isFalse);
  });

  test('человек стоит: движения нет', () {
    final r = analyzeDraw(
      person(const {0: rest, 2000: rest}, noise: 0.01),
      hand: Hand.right,
    );
    expect(r.problem, contains('не найдено'));
  });

  test('кисть не видна: просит переставить камеру', () {
    final r = analyzeDraw(person(draw, visibility: 0.2), hand: Hand.right);
    expect(r.problem, contains('Переставьте камеру'));
    expect(r.phases, isEmpty);
  });

  test('пустая запись не ломает разбор', () {
    expect(analyzeDraw(const [], hand: Hand.right).problem, isNotNull);
    expect(
      analyzeDraw([
        for (var i = 0; i < 40; i++) PoseSample(i * 33, const []),
      ], hand: Hand.right).problem,
      isNotNull,
    );
  });

  test('вторая рука опоздала: об этом подсказка', () {
    final r = analyzeDraw(
      person(draw, support: const {0: rest, 1000: rest, 1500: out, 2500: out}),
      hand: Hand.right,
    );
    expect(adviceFor(r), contains('Вторая рука'));
  });

  test('долгий хват', () {
    final r = analyzeDraw(
      person(const {
        0: rest,
        500: rest,
        700: holster,
        1700: holster,
        2000: out,
        3000: out,
      }),
      hand: Hand.right,
    );
    expect(adviceFor(r), contains('хват'));
  });

  test('ручная правка и сохранение', () {
    final r = analyzeDraw(person(draw), hand: Hand.right);
    final bad = r.withPhase(Phase.presented, 100);
    expect(bad.isComplete, isFalse);
    expect(adviceFor(bad), contains('не по порядку'));
    expect(r.toClickMs, isNull);
    final heard = r.withClick(1700);
    expect(heard.toClickMs, 1700 - r.phases[Phase.start]!);
    expect(DrawResult.fromJson(heard.toJson()).clickMs, 1700);
    final copy = DrawResult.fromJson(r.toJson());
    expect(copy.phases, r.phases);
    expect(copy.totalMs, r.totalMs);
  });
}
