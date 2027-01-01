# Разбор похожих проектов: итоги

Состояние на 2027-01-01. Сами приложения не запускались: сведения взяты из кода, описаний и страниц проектов. Точность распознавания подтвердить нельзя.

«Живым» считался проект, где не меньше 50 коммитов, не меньше 10 дней с коммитами и есть коммиты за последние три месяца.

## Главное

Среди проверенных не нашлось тренера для холостой тренировки, который сразу распознаёт фазы движения, проверяет их порядок и подсказывает голосом. [Вывод] Его стоит собирать из частей: звук даёт время, камера даёт фазы, голос говорит между повторами.

## Что взять за образец

| Проект | Лицензия | Что полезно |
| --- | --- | --- |
| [Simple Shot Timer](https://github.com/Mr-Jami/simple-shot-timer/) | GPL-3.0 и условия NOTICE | Идея: отсчёт от сигнала, услышанного микрофоном. Камеры и голоса нет |
| [OOSST](https://github.com/KajbaM/oosst) | AGPL-3.0 | Идея: распознавание щелчка с обучением под оружие |
| [opendryfire](https://github.com/aysark/opendryfire) | Apache-2.0 | Образец детектора щелчка. Порог «живого» не проходит: 7 коммитов |
| [Kinovea](https://github.com/Kinovea/Kinovea) | GPL-2.0 | Идея: наложение двух видео с общей точкой отсчёта |
| [Fitness Trainer](https://github.com/yakupzengin/fitness-trainer-pose-estimation) | MIT | Переход между стадиями упражнения |
| [Sports2D](https://github.com/davidpagnon/Sports2D) | BSD-3-Clause | Расчёт углов суставов |
| [MediaPipe](https://github.com/google-ai-edge/mediapipe) | Apache-2.0 | Точки тела и кисти |
| [Sportsbox 3D Golf](https://apps.apple.com/app/id1578921026) | Закрытый продукт | Модель продукта: один телефон, эталон, наложение, озвучивание |

Для живого диалога после первой версии: [Vision Agents](https://github.com/GetStream/Vision-Agents) (Apache-2.0), [LiveKit Agents](https://github.com/livekit/agents) (Apache-2.0), [Pipecat](https://github.com/pipecat-ai/pipecat) (BSD-2-Clause).

## Готовые части

Версии и лицензии проверены на pub.dev и в файлах репозиториев 2027-01-01. Ничего из этого не запускалось.

| Часть | Что взять | Лицензия | Обновление |
| --- | --- | --- | --- |
| Щелчок и отсчёт от сигнала | `src/opendryfire/audio.py` и тесты из [opendryfire](https://github.com/aysark/opendryfire), переписать с Python на Dart | Apache-2.0 | 2026-09-06, 7 коммитов |
| Запись с микрофона | [flutter_recorder](https://pub.dev/packages/flutter_recorder): поток звука, режим без шумоподавления | Apache-2.0 | 2026-12-22 |
| Стартовый сигнал | [flutter_soloud](https://pub.dev/packages/flutter_soloud) | MIT | 2026-12-31 |
| Голос | [flutter_tts](https://pub.dev/packages/flutter_tts) | MIT | 2026-01-05 |
| Съёмка | [camera](https://pub.dev/packages/camera) | BSD-3-Clause | 2026-10-27 |
| Точки тела | [mediapipe_vision](https://pub.dev/packages/mediapipe_vision), есть режим для видеофайла | Apache-2.0 | 2026-12-17 |
| Точки тела, запасной вариант | [google_mlkit_pose_detection](https://pub.dev/packages/google_mlkit_pose_detection) | MIT (обёртка) | 2026-11-13 |
| Порядок фаз | Устройство описаний упражнений из [Fitness Trainer](https://github.com/yakupzengin/fitness-trainer-pose-estimation): файл YAML и переходы между состояниями | MIT | 2026-11-25 |
| Два видео друг на друге | [video_player](https://pub.dev/packages/video_player), два слоя со сдвигом по сигналу | BSD-3-Clause | 2026-10-02 |
| История и графики | [drift](https://pub.dev/packages/drift), [fl_chart](https://pub.dev/packages/fl_chart) | MIT | 2026-12-09, 2026-11-27 |
| Попадания лазером, позже | `src/opendryfire/detect.py` из opendryfire | Apache-2.0 | 2026-09-06 |

Не брать: `mic_stream` (GPL-3.0), `vosk_flutter` (последняя версия в 2023 году), `flutter_aubio` (автор просит не использовать в готовых продуктах).

[Предположение] Кадры из видеофайла придётся доставать небольшим своим кодом для Android: среди просмотренных пакетов нет распространённого и обновляемого.

Перед продажей нужен юрист: в США выдан [патент 12624916](https://www.goveda.com/patent/US-12624916-B2) на устройство для холостой тренировки, которое узнаёт звук микрофоном. Касается ли он приложения для телефона, не проверено.

## Что реально распознать

| Действие | Чем | Ожидание |
| --- | --- | --- |
| Сигнал и щелчок | Микрофон | [Вывод] Реально после калибровки |
| Начало, извлечение, вынос | Поза тела | [Вывод] Реально, точность нужно измерить |
| Хват и перезарядка | Точки кисти | [Предположение] Частично: оружие закрывает пальцы |
| Палец на спуске, мелкий рывок | Обычная камера | [Предположение] Ненадёжно, нужен датчик |

Время берётся со звука: при 30 кадрах в секунду один кадр длится 33 мс.

[Gemini Live](https://firebase.google.com/docs/ai-logic/live-api/limits-and-specs) получает 1 кадр в секунду, документация не рекомендует его для быстро меняющегося видео. [Вывод] Извлечение может целиком попасть между кадрами, поэтому движение должен считать телефон.
