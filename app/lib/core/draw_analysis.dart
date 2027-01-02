import 'dart:math';

/// Точка тела. Координаты в одном масштабе по обеим осям, y растёт вниз.
class BodyPoint {
  const BodyPoint(this.x, this.y, this.visibility);
  final double x, y, visibility;
}

/// Точки тела в одном кадре. [points] пуст, если человек не найден.
/// Нумерация как в MediaPipe Pose: 33 точки.
class PoseSample {
  const PoseSample(this.ms, this.points);
  final int ms;
  final List<BodyPoint> points;
}

enum Hand { right, left }

enum Phase {
  start('Начало движения'),
  holster('Рука у кобуры'),
  pull('Извлечение'),
  presented('Вынос');

  const Phase(this.title);
  final String title;
}

/// Итог разбора одного повтора. Фаза, которой нет в [phases], не найдена.
class DrawResult {
  const DrawResult({
    required this.phases,
    this.supportStartMs,
    this.clickMs,
    this.problem,
  });

  final Map<Phase, int> phases;

  /// Когда начала двигаться вторая рука. null: не видно или не двигалась.
  final int? supportStartMs;

  /// Щелчок спуска по звуку. null: не услышан.
  final int? clickMs;

  /// Почему разбор невозможен. null: препятствий нет.
  final String? problem;

  List<Phase> get missing =>
      Phase.values.where((p) => !phases.containsKey(p)).toList();

  /// Чистый повтор: найдены все фазы и они идут по порядку.
  bool get isComplete {
    if (problem != null || missing.isNotEmpty) return false;
    final t = [for (final p in Phase.values) phases[p]!];
    return t[0] < t[1] && t[1] <= t[2] && t[2] < t[3];
  }

  int? get totalMs =>
      isComplete ? phases[Phase.presented]! - phases[Phase.start]! : null;

  DrawResult withPhase(Phase phase, int ms) => DrawResult(
    phases: {...phases, phase: ms},
    supportStartMs: supportStartMs,
    clickMs: clickMs,
  );

  DrawResult withClick(int? ms) => DrawResult(
    phases: phases,
    supportStartMs: supportStartMs,
    clickMs: ms,
    problem: problem,
  );

  /// От начала движения до щелчка. Только для чистого повтора.
  int? get toClickMs =>
      isComplete && clickMs != null ? clickMs! - phases[Phase.start]! : null;

  Map<String, dynamic> toJson() => {
    'phases': {for (final e in phases.entries) e.key.name: e.value},
    'supportStartMs': supportStartMs,
    'clickMs': clickMs,
    'problem': problem,
  };

  factory DrawResult.fromJson(Map<String, dynamic> json) => DrawResult(
    phases: {
      for (final e in (json['phases'] as Map<String, dynamic>).entries)
        Phase.values.byName(e.key): e.value as int,
    },
    supportStartMs: json['supportStartMs'] as int?,
    clickMs: json['clickMs'] as int?,
    problem: json['problem'] as String?,
  );
}

/// Пороги подобраны на искусственных движениях. Их нужно уточнить по записям
/// с телефона. Длины выражены в долях туловища (от плеча до бедра).
class DrawLimits {
  const DrawLimits({
    this.minVisibility = 0.5,
    this.maxHiddenShare = 0.3,
    this.moved = 0.12,
    this.holsterZone = 0.5,
    this.nearHolster = 0.1,
    this.minReach = 0.7,
    this.fullReachShare = 0.9,
    this.shoulderBand = 0.4,
    this.lateSupportMs = 200,
    this.longGripShare = 0.4,
  });

  final double minVisibility, maxHiddenShare, moved, holsterZone, nearHolster;
  final double minReach, fullReachShare, shoulderBand, longGripShare;
  final int lateSupportMs;
}

class _Track {
  _Track(this.ms, this.x, this.y);
  final int ms;
  final double x, y;
  double distanceTo(double ox, double oy) =>
      sqrt(pow(x - ox, 2) + pow(y - oy, 2));
}

/// Находит фазы извлечения в записи, снятой сбоку.
DrawResult analyzeDraw(
  List<PoseSample> samples, {
  required Hand hand,
  DrawLimits limits = const DrawLimits(),
}) {
  final right = hand == Hand.right;
  final shoulder = right ? 12 : 11, wrist = right ? 16 : 15;
  final hip = right ? 24 : 23, otherWrist = right ? 15 : 16;

  bool seen(PoseSample s, List<int> ids) =>
      s.points.length == 33 &&
      ids.every((i) => s.points[i].visibility >= limits.minVisibility);

  final good = samples.where((s) => seen(s, [shoulder, wrist, hip])).toList();
  if (samples.length < 10 ||
      good.length < 10 ||
      good.length < samples.length * (1 - limits.maxHiddenShare)) {
    return const DrawResult(
      phases: {},
      problem: 'Плохо видно плечо, кисть или бедро. Переставьте камеру.',
    );
  }

  final torso = _median([
    for (final s in good)
      sqrt(
        pow(s.points[shoulder].x - s.points[hip].x, 2) +
            pow(s.points[shoulder].y - s.points[hip].y, 2),
      ),
  ]);
  if (torso <= 0) {
    return const DrawResult(phases: {}, problem: 'Не удалось измерить рост.');
  }

  // Кисть относительно бедра: так шаг корпуса не считается движением руки.
  List<_Track> track(List<PoseSample> from, int point, int origin) => _smooth([
    for (final s in from)
      _Track(
        s.ms,
        (s.points[point].x - s.points[origin].x) / torso,
        (s.points[point].y - s.points[origin].y) / torso,
      ),
  ]);

  final toHip = track(good, wrist, hip);
  final toShoulder = track(good, wrist, shoulder);
  final phases = <Phase, int>{};

  final startIndex = _firstMove(toHip, limits.moved);
  if (startIndex == null) {
    return const DrawResult(phases: {}, problem: 'Движение руки не найдено.');
  }
  phases[Phase.start] = toHip[startIndex].ms;

  // Вынос: рука вытянута вперёд на уровне плеча и остаётся там.
  final reach = [
    for (final p in toShoulder)
      p.y.abs() <= limits.shoulderBand ? p.x.abs() : 0.0,
  ];
  final maxReach = reach.reduce(max);
  int? presentedIndex;
  if (maxReach >= limits.minReach) {
    bool out(int i) => reach[i] >= maxReach * limits.fullReachShare;
    for (var i = startIndex; i + 2 < reach.length; i++) {
      if (out(i) && out(i + 1) && out(i + 2)) {
        presentedIndex = i;
        break;
      }
    }
  }
  if (presentedIndex != null) {
    phases[Phase.presented] = toHip[presentedIndex].ms;
  }

  // Рука у кобуры: ближайшее к бедру место до выноса.
  final end = presentedIndex ?? toHip.length;
  if (end > startIndex) {
    var near = startIndex;
    for (var i = startIndex; i < end; i++) {
      if (toHip[i].distanceTo(0, 0) < toHip[near].distanceTo(0, 0)) near = i;
    }
    if (toHip[near].distanceTo(0, 0) <= limits.holsterZone) {
      bool close(int i) =>
          toHip[i].distanceTo(toHip[near].x, toHip[near].y) <=
          limits.nearHolster;
      var first = near, last = near;
      while (first > startIndex && close(first - 1)) {
        first--;
      }
      while (last + 1 < end && close(last + 1)) {
        last++;
      }
      phases[Phase.holster] = toHip[first].ms;
      if (last + 1 < toHip.length) phases[Phase.pull] = toHip[last].ms;
    }
  }

  int? support;
  final other = samples.where((s) => seen(s, [otherWrist, hip])).toList();
  if (other.length >= samples.length * (1 - limits.maxHiddenShare)) {
    final t = track(other, otherWrist, hip);
    final i = _firstMove(t, limits.moved);
    if (i != null) support = t[i].ms;
  }

  return DrawResult(phases: phases, supportStartMs: support);
}

/// Одна подсказка для голоса. Если фазы найдены не все, оценки нет.
String adviceFor(DrawResult r, {DrawLimits limits = const DrawLimits()}) {
  if (r.problem != null) return r.problem!;
  if (!r.isComplete) {
    return r.missing.isEmpty
        ? 'Фазы идут не по порядку. Повтор без оценки.'
        : 'Не вижу фазу: ${r.missing.first.title.toLowerCase()}. '
              'Повтор без оценки.';
  }
  final p = r.phases;
  final late = r.supportStartMs == null
      ? 0
      : r.supportStartMs! - p[Phase.start]!;
  if (late > limits.lateSupportMs) {
    return 'Вторая рука начала позже на ${seconds(late)}. '
        'Начинайте обеими руками вместе.';
  }
  final grip = p[Phase.pull]! - p[Phase.holster]!;
  if (grip > r.totalMs! * limits.longGripShare) {
    return 'Больше всего времени ушло на хват: ${seconds(grip)}.';
  }
  final toHolster = p[Phase.holster]! - p[Phase.start]!;
  final out = p[Phase.presented]! - p[Phase.pull]!;
  return out >= toHolster
      ? 'Самый долгий отрезок: от кобуры до выноса, ${seconds(out)}.'
      : 'Самый долгий отрезок: рука к кобуре, ${seconds(toHolster)}.';
}

/// Одна цифра после запятой: точнее кадры не позволяют.
String seconds(int ms) =>
    '${(ms / 1000).toStringAsFixed(1).replaceAll('.', ',')} с';

int? _firstMove(List<_Track> t, double moved) {
  final n = min(5, t.length);
  final restX = _median([for (final p in t.take(n)) p.x]);
  final restY = _median([for (final p in t.take(n)) p.y]);
  for (var i = 0; i + 1 < t.length; i++) {
    if (t[i].distanceTo(restX, restY) > moved &&
        t[i + 1].distanceTo(restX, restY) > moved) {
      return i;
    }
  }
  return null;
}

List<_Track> _smooth(List<_Track> t) => [
  for (var i = 0; i < t.length; i++)
    if (i == 0 || i == t.length - 1)
      t[i]
    else
      _Track(
        t[i].ms,
        _median([t[i - 1].x, t[i].x, t[i + 1].x]),
        _median([t[i - 1].y, t[i].y, t[i + 1].y]),
      ),
];

double _median(List<double> v) {
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}
