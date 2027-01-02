import 'package:material_ui/material_ui.dart';

import '../platform/voice.dart';

/// Без этого экрана серия не начинается. Отметки не запоминаются.
class SafetyScreen extends StatefulWidget {
  const SafetyScreen({super.key, required this.next, required this.action});

  /// Экран, который открывается после подтверждения.
  final WidgetBuilder next;
  final String action;

  @override
  State<SafetyScreen> createState() => _SafetyScreenState();
}

class _SafetyScreenState extends State<SafetyScreen> {
  static const _checks = [
    'Я проверил: оружие разряжено, патронник и магазин пусты',
    'Патронов в комнате нет',
    'За мишенью надёжная преграда',
    'Телефон стоит сбоку. На линии ствола нет ни телефона, ни людей',
  ];
  final _done = List.filled(_checks.length, false);

  @override
  void initState() {
    super.initState();
    voice.say(
      'Проверьте, что оружие разряжено и патронов в комнате нет. '
      'Отметьте все пункты на экране.',
    );
  }

  @override
  void dispose() {
    voice.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Безопасность')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Приложение не может проверить оружие. Это делаете только вы.',
        ),
        for (var i = 0; i < _checks.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_checks[i]),
            value: _done[i],
            onChanged: (v) => setState(() => _done[i] = v ?? false),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _done.every((d) => d)
              ? () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(builder: widget.next),
                )
              : null,
          child: Text(widget.action),
        ),
      ],
    ),
  );
}
