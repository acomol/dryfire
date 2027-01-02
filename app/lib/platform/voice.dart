import 'package:flutter_tts/flutter_tts.dart';

/// Голос телефона. Если русского голоса нет, приложение работает молча:
/// весь текст есть и на экране.
class Voice {
  final _tts = FlutterTts();
  bool _ready = false;

  Future<void> say(String text) async {
    try {
      if (!_ready) {
        await _tts.setLanguage('ru-RU');
        await _tts.awaitSpeakCompletion(true);
        _ready = true;
      }
      await _tts.stop();
      await _tts.speak(spoken(text)).timeout(const Duration(seconds: 15));
    } catch (_) {
      // Сбой голоса не должен мешать тренировке.
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// «1,2 с» голос прочитал бы буквой.
String spoken(String text) => text.replaceAllMapped(
  RegExp(r'(\d) с(?=[.,]|$)'),
  (m) => '${m[1]} секунды',
);

final voice = Voice();
