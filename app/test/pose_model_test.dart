import 'dart:io';
import 'dart:typed_data';

import 'package:dryfire/core/draw_analysis.dart';
import 'package:dryfire/platform/video_frames.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';

/// Настоящая модель на настоящем фото. Фото в репозиторий не кладём:
/// POSE_PHOTO=фото.jpg POSE_MODEL=модель.task flutter test test/pose_model_test.dart
void main() {
  final photo = Platform.environment['POSE_PHOTO'];
  final model = Platform.environment['POSE_MODEL'];

  test(
    'модель находит 33 точки тела',
    () async {
      final task = await PoseLandmarker.create(
        PoseLandmarkerOptions(
          modelBytes: Uint8List.fromList(File(model!).readAsBytesSync()),
        ),
      );
      final r = await task.detect(VisionImage.fromFile(photo!));
      await task.dispose();
      final PoseSample s = toSample(r, 0);
      expect(s.points, hasLength(33));
      expect(s.points[11].visibility, greaterThan(0.5));
      // Плечи выше бёдер, координаты в пикселях.
      expect(s.points[11].y, lessThan(s.points[23].y));
      expect(s.points[11].y, greaterThan(1));
    },
    skip: photo == null || model == null
        ? 'нужны POSE_PHOTO и POSE_MODEL'
        : false,
  );
}
