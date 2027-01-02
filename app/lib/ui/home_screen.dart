import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/draw_analysis.dart';
import '../platform/firearm_store.dart';
import '../platform/rep_store.dart';
import 'firearms_screen.dart';
import 'pick_moment_screen.dart';
import 'record_screen.dart';
import 'rep_screen.dart';
import 'safety_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  var _hand = Hand.right;
  List<String> _reps = const [];

  @override
  void initState() {
    super.initState();
    _reload();
    firearmStore.load();
  }

  Future<void> _reload() async {
    try {
      final reps = await repStore.all();
      if (mounted) setState(() => _reps = reps);
    } catch (_) {
      // Список повторов не главное: экран работает и без него.
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    await _reload();
  }

  Future<void> _pick() async {
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    await _open(PickMomentScreen(path: file.path, hand: _hand));
  }

  String _title(String path) {
    final ms = int.tryParse(path.split('/').last.replaceAll('.mp4', ''));
    if (ms == null) return 'Повтор';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)} в ${two(d.hour)}:${two(d.minute)}:'
        '${two(d.second)}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dryfire')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Рука, которой извлекаете оружие'),
        const SizedBox(height: 8),
        SegmentedButton<Hand>(
          segments: const [
            ButtonSegment(value: Hand.left, label: Text('Левая')),
            ButtonSegment(value: Hand.right, label: Text('Правая')),
          ],
          selected: {_hand},
          onSelectionChanged: (s) => setState(() => _hand = s.first),
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: firearmStore,
          builder: (context, _) {
            final f = firearmStore.current;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(f?.name ?? 'Оружие не выбрано'),
              subtitle: Text(
                f?.threshold == null
                    ? 'Звук щелчка не настроен'
                    : 'Звук щелчка настроен',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(const FirearmsScreen()),
            );
          },
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => _open(
            SafetyScreen(
              action: 'Подтверждаю, начать серию',
              next: (_) => RecordScreen(hand: _hand),
            ),
          ),
          icon: const Icon(Icons.videocam),
          label: const Text('Начать серию'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pick,
          icon: const Icon(Icons.video_library),
          label: const Text('Разобрать готовое видео'),
        ),
        const SizedBox(height: 24),
        if (_reps.isNotEmpty)
          Text('Повторы', style: Theme.of(context).textTheme.titleMedium),
        for (final path in _reps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_title(path)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(RepScreen(path: path, hand: _hand, saved: true)),
          ),
        const SizedBox(height: 16),
        const Text(
          'Видео хранится только на этом телефоне. '
          'Пробная версия: точность фаз и щелчка ещё не измерена.',
        ),
      ],
    ),
  );
}
