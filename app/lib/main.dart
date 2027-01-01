import 'package:material_ui/material_ui.dart';

import 'ui/home_screen.dart';

void main() => runApp(const DryfireApp());

class DryfireApp extends StatelessWidget {
  const DryfireApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Dryfire',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.teal,
        brightness: Brightness.dark,
      ),
    ),
    home: const HomeScreen(),
  );
}
