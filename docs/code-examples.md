# Открытый код для примера

Состояние на 2027-01-01. Владелец решил: чужое изучаем на примерах, своё пишем сами. Закрытые приложения не вскрываем, поэтому для каждой функции взят открытый код, который решает ту же задачу.

| Функция | У кого видели | Открытый пример | Чему учит | Лицензия | У нас |
| --- | --- | --- | --- | --- | --- |
| Скелет на видео | Reshoot | [flutter-mediapipe](https://github.com/google/flutter-mediapipe) | Как запустить модель тела на телефоне | Apache-2.0 | Готово: `video_frames.dart`, `frame_view.dart` |
| Разбор записанного видео | Reshoot | [PoseLandmarkerHelper.kt](https://github.com/googlesamples/mediapipe/blob/main/examples/pose_landmarker/android/app/src/main/java/com/google/mediapipe/examples/poselandmarker/PoseLandmarkerHelper.kt), [описание](https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker/android) | Кадры по очереди с отметкой времени | Apache-2.0 | Готово: `VideoFrames.kt` |
| Отрезки и порядок движения | MantisX | [base_exercise.py](https://github.com/yakupzengin/fitness-trainer-pose-estimation/blob/main/exercises/base_exercise.py) | Упражнение как цепочка стадий | MIT | Готово: `draw_analysis.dart` |
| Запись повтора | Reshoot | [camera](https://github.com/flutter/packages/tree/main/packages/camera/camera) | Запись видео со звуком | BSD-3-Clause | Готово: `record_screen.dart` |
| Голос | Drill | [flutter_tts](https://pub.dev/packages/flutter_tts) | Речь без интернета | MIT | Готово: `voice.dart` |
| Щелчок, профиль оружия, проверка микрофона | DryFire, Dry Fire Pro | `src/opendryfire/audio.py` в [opendryfire](https://github.com/aysark/opendryfire) | Поиск короткого звука на фоне шума, есть тесты | Apache-2.0 | Готово своим способом: `click_detector.dart`, `mic_check_screen.dart` |
| Наложение на лучший повтор | Sportsbox | [Kinovea](https://github.com/Kinovea/Kinovea) | Только идея общей точки отсчёта, код не берём | GPL-2.0 | Позже |
| Лазер | Laser Academy | `src/opendryfire/detect.py` в opendryfire | Поиск точки лазера на мишени | Apache-2.0 | Позже |

Чужой код в приложение не скопирован. Пакеты `mediapipe_vision`, `mediapipe_core`, `camera`, `image_picker`, `path_provider`, `flutter_tts`, `record` (BSD-3-Clause) и `material_ui` подключены как зависимости.

[Непроверено] Код Fitness Trainer и примера Google на GitHub в этот раз не открылся: схема взята из их описаний и из документации.
