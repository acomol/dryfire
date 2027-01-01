# Приложение

Android 9 и новее. Записывает извлечение сбоку, находит точки тела, делит движение на фазы и говорит одну подсказку.

| Папка | Что внутри |
| --- | --- |
| `lib/core` | Правила фаз. Не зависят от телефона, проверяются тестами |
| `lib/platform` | Кадры из видео, модель тела, голос, хранение |
| `lib/ui` | Экраны |
| `android/.../VideoFrames.kt` | Чтение кадров средствами Android |

Сборка:

```sh
cd app
flutter pub get
dart run mediapipe_core:bundle_models
flutter test
flutter build apk --release --target-platform android-arm64
```

Готовый файл собирает GitHub Actions: вкладка Actions, последняя сборка `app`, файл `dryfire-apk`.

Пороги в `DrawLimits` подобраны на искусственных движениях. [Непроверено] На настоящих записях они ещё не проверялись.
