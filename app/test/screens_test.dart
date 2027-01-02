import 'dart:typed_data';

import 'package:dryfire/core/draw_analysis.dart';
import 'package:dryfire/core/firearm.dart';
import 'package:dryfire/main.dart';
import 'package:dryfire/platform/firearm_store.dart';
import 'package:dryfire/platform/video_frames.dart';
import 'package:dryfire/platform/voice.dart';
import 'package:dryfire/ui/firearms_screen.dart';
import 'package:dryfire/ui/frame_view.dart';
import 'package:dryfire/ui/mic_check_screen.dart';
import 'package:dryfire/ui/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('голос произносит секунды словом', () {
    expect(
      spoken('До щелчка 1,2 с. Хват: 0,4 с.'),
      'До щелчка 1,2 секунды. Хват: 0,4 секунды.',
    );
    expect(spoken('Шаг 2 слева'), 'Шаг 2 слева');
  });

  testWidgets('серия не начинается, пока не отмечены все пункты', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: SafetyScreen(action: 'Начать', next: (_) => const Text('дальше')),
      ),
    );
    FilledButton button() =>
        t.widget<FilledButton>(find.byType(FilledButton, skipOffstage: false));
    expect(button().onPressed, isNull);

    final boxes = find.byType(CheckboxListTile);
    expect(boxes, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      expect(button().onPressed, isNull);
      await t.tap(boxes.at(i));
      await t.pump();
    }
    expect(button().onPressed, isNotNull);

    await t.tap(boxes.at(1));
    await t.pump();
    expect(button().onPressed, isNull);
  });

  testWidgets('настройка звука идёт только через проверку оружия', (t) async {
    firearmStore.all = [const Firearm('Проба')];
    await t.pumpWidget(const MaterialApp(home: FirearmsScreen()));
    await t.tap(find.byTooltip('Настроить звук'));
    await t.pumpAndSettle();
    expect(find.byType(SafetyScreen), findsOneWidget);
    expect(find.byType(MicCheckScreen), findsNothing);
  });

  testWidgets('экран настройки помещается на маленьком телефоне', (t) async {
    t.view.physicalSize = const Size(320, 560);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const MaterialApp(home: MicCheckScreen(firearm: Firearm('Проба'))),
    );
    expect(t.takeException(), isNull);
    expect(find.text('Щелчок 1 из 3'), findsOneWidget);
  });

  testWidgets('с главного экрана к записи ведёт только проверка', (t) async {
    await t.pumpWidget(const DryfireApp());
    await t.tap(find.text('Начать серию'));
    await t.pumpAndSettle();
    expect(find.byType(SafetyScreen), findsOneWidget);
  });

  testWidgets('кадр со скелетом рисуется', (t) async {
    final frame = Frame(0, 40, 80, Uint8List(40 * 80 * 4))
      ..pose = PoseSample(0, [
        for (var i = 0; i < 33; i++) BodyPoint(i.toDouble(), i * 2.0, 1),
      ]);
    await t.runAsync(() async {
      await t.pumpWidget(
        MaterialApp(
          home: Center(child: FrameView(frame: frame)),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pump();
    expect(t.takeException(), isNull);
  });
}
