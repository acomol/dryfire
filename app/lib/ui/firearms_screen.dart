import 'package:material_ui/material_ui.dart';

import '../core/firearm.dart';
import '../platform/firearm_store.dart';
import 'mic_check_screen.dart';
import 'safety_screen.dart';

class FirearmsScreen extends StatelessWidget {
  const FirearmsScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(),
    );
    if (name != null && name.trim().isNotEmpty) {
      await firearmStore.add(name.trim());
    }
  }

  void _tune(BuildContext context, Firearm f) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      // Настройка требует нажимать на спуск, поэтому сначала проверка оружия.
      builder: (_) => SafetyScreen(
        action: 'Подтверждаю, начать настройку',
        next: (_) => MicCheckScreen(firearm: f),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Моё оружие')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _add(context),
      icon: const Icon(Icons.add),
      label: const Text('Добавить'),
    ),
    body: ListenableBuilder(
      listenable: firearmStore,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const Text(
            'Каждое оружие щёлкает по-своему. Добавьте своё и настройте звук.',
          ),
          const SizedBox(height: 8),
          for (final f in firearmStore.all)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                f == firearmStore.current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              title: Text(f.name),
              subtitle: Text(
                f.threshold == null ? 'Звук не настроен' : 'Звук настроен',
              ),
              onTap: () => firearmStore.select(f),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Настроить звук',
                    onPressed: () => _tune(context, f),
                    icon: const Icon(Icons.tune),
                  ),
                  IconButton(
                    tooltip: 'Удалить профиль',
                    onPressed: () => firearmStore.remove(f),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Название оружия'),
    content: TextField(
      controller: _name,
      autofocus: true,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _name.text),
        child: const Text('Сохранить'),
      ),
    ],
  );
}
