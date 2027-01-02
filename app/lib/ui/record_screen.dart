import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../core/draw_analysis.dart';
import '../platform/rep_store.dart';
import '../platform/voice.dart';
import 'rep_screen.dart';

const _recordTime = Duration(seconds: 6);

class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, required this.hand});
  final Hand hand;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen>
    with WidgetsBindingObserver {
  CameraController? _camera;
  String? _status;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    voice.stop();
    super.dispose();
  }

  /// Уход из приложения заканчивает серию: после возврата нужна новая
  /// проверка оружия. Окно разрешений камеры серию не прерывает.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && mounted) {
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  Future<void> _openCamera() async {
    CameraController? camera;
    try {
      final all = await availableCameras();
      final back = all.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => all.first,
      );
      // Звук пишется вместе с видео: по нему позже найдём щелчок.
      camera = CameraController(back, ResolutionPreset.high);
      await camera.initialize();
      await camera.prepareForVideoRecording();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      setState(() => _camera = camera);
    } catch (e) {
      await camera?.dispose();
      if (mounted) {
        setState(() => _error = 'Камера не открылась. Проверьте разрешения.');
      }
    }
  }

  Future<void> _record() async {
    final camera = _camera!;
    setState(() {
      _busy = true;
      _error = null;
      _status = 'Займите место';
    });
    try {
      await voice.say('Займите место. Запись через пять секунд.');
      await Future<void>.delayed(const Duration(seconds: 5));
      if (!mounted) return;
      await voice.say('Пишу. Начинайте.');
      if (!mounted) return;
      await camera.startVideoRecording();
      setState(() => _status = 'Запись');
      // Пока идёт движение, голос молчит.
      await Future<void>.delayed(_recordTime);
      if (!mounted) return;
      final file = await camera.stopVideoRecording();
      final path = await repStore.add(file.path);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RepScreen(
            path: path,
            hand: widget.hand,
            saved: true,
            speak: true,
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Запись не удалась: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return Scaffold(
      appBar: AppBar(title: const Text('Повтор')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: camera == null
                    ? (_error == null
                          ? const CircularProgressIndicator()
                          : const SizedBox())
                    : CameraPreview(camera),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    _error ??
                        _status ??
                        'В кадре должны быть голова, обе руки и кобура.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => Navigator.pop(context),
                          child: const Text('Закончить серию'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: camera == null || _busy ? null : _record,
                          child: const Text('Записать повтор'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
