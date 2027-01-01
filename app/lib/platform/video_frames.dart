import 'dart:typed_data';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:mediapipe_vision/mediapipe_vision.dart';

import '../core/draw_analysis.dart';

class Frame {
  Frame(this.ms, this.width, this.height, this.rgba);
  final int ms, width, height;
  final Uint8List rgba;
  PoseSample? pose;
}

const _channel = MethodChannel('dryfire/frames');
const _maxSide = 480;

/// Время всех кадров видео в миллисекундах.
Future<List<int>> frameTimes(String path) async =>
    (await _channel.invokeMethod<Int64List>('times', {'path': path}))!;

/// [count] кадров, начиная с номера [start], через [step].
Future<List<Frame>> readFrames(
  String path,
  List<int> times, {
  required int start,
  int count = 1,
  int step = 1,
}) async {
  final raw = await _channel.invokeListMethod<Map<Object?, Object?>>('frames', {
    'path': path,
    'start': start,
    'count': count,
    'step': step,
    'maxSide': _maxSide,
  });
  return [
    for (final f in raw!)
      Frame(
        times[f['index']! as int],
        f['width']! as int,
        f['height']! as int,
        f['rgba']! as Uint8List,
      ),
  ];
}

/// Кадры отрезка вместе с точками тела. Кадров не больше [maxFrames]:
/// на длинном отрезке они берутся через один или реже.
Future<List<Frame>> analyzeVideo(
  String path, {
  required int fromMs,
  required int lengthMs,
  void Function(double)? onProgress,
  int maxFrames = 180,
}) async {
  final times = await frameTimes(path);
  final first = times.indexWhere((t) => t >= fromMs);
  if (first < 0) throw StateError('В этом месте видео кадров нет');
  var end = times.indexWhere((t) => t > fromMs + lengthMs);
  if (end < 0) end = times.length;
  final step = ((end - first) / maxFrames).ceil().clamp(1, 1000);
  final total = ((end - first) / step).ceil();

  final task = await PoseLandmarker.create(
    PoseLandmarkerOptions(
      model: VisionModels.poseLandmarker,
      runningMode: RunningMode.video,
    ),
  );
  try {
    final frames = <Frame>[];
    var lastMs = -1;
    for (var done = 0; done < total; done += 12) {
      final part = await readFrames(
        path,
        times,
        start: first + done * step,
        count: (total - done).clamp(1, 12),
        step: step,
      );
      for (final f in part) {
        if (f.ms <= lastMs) continue;
        lastMs = f.ms;
        final r = await task.detectForVideo(
          VisionImage.fromPixels(
            pixels: f.rgba,
            width: f.width,
            height: f.height,
            format: VisionPixelFormat.rgba,
          ),
          timestampMilliseconds: f.ms,
        );
        f.pose = toSample(r, f.ms);
        frames.add(f);
      }
      onProgress?.call((done + part.length) / total);
    }
    return frames;
  } finally {
    await task.dispose();
  }
}

/// Переводит ответ модели в пиксели: масштаб по обеим осям становится общим.
PoseSample toSample(PoseLandmarkerResult r, int ms) => PoseSample(ms, [
  if (r.poseLandmarks.isNotEmpty)
    for (final p in r.poseLandmarks.first)
      BodyPoint(p.x * r.imageWidth, p.y * r.imageHeight, p.visibility ?? 0),
]);
