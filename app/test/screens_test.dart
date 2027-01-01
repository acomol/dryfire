import 'dart:typed_data';

import 'package:dryfire/core/draw_analysis.dart';
import 'package:dryfire/main.dart';
import 'package:dryfire/platform/video_frames.dart';
import 'package:dryfire/ui/frame_view.dart';
import 'package:dryfire/ui/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('серия не начинается, пока не отмечены все пункты', (t) async {
    await t.pumpWidget(const MaterialApp(home: SafetyScreen(hand: Hand.right)));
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
