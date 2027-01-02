import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import '../core/click_detector.dart';
import 'video_frames.dart';

/// Слушает микрофон. Звук не сохраняется: остаётся только громкость.
class SoundListener {
  final _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  LevelMeter _meter = LevelMeter(_rate);
  static const _rate = 44100;

  List<double> get levels => _meter.levels;

  /// false: нет разрешения на микрофон.
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    _meter = LevelMeter(_rate);
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _rate,
        numChannels: 1,
        // Тот же вид микрофона, с которым пишется видео.
        androidConfig: AndroidRecordConfig(
          audioSource: AndroidAudioSource.camcorder,
        ),
      ),
    );
    final meter = _meter;
    _sub = stream.listen((b) => meter.add(toSamples(b)));
    return true;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    await _recorder.stop();
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _recorder.dispose();
  }
}
