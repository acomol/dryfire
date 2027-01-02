import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/draw_analysis.dart';

/// Повторы в закрытой папке приложения: видео и файл с фазами рядом.
class RepStore {
  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/reps').create();
  }

  Future<String> add(String recordedPath) async {
    final name = DateTime.now().millisecondsSinceEpoch;
    final target = '${(await _dir()).path}/$name.mp4';
    await File(recordedPath).copy(target);
    await File(recordedPath).delete();
    return target;
  }

  Future<List<String>> all() async => [
    await for (final f in (await _dir()).list())
      if (f.path.endsWith('.mp4')) f.path,
  ]..sort((a, b) => b.compareTo(a));

  Future<void> delete(String path) async {
    for (final p in [path, '$path.json']) {
      if (await File(p).exists()) await File(p).delete();
    }
  }

  Future<void> saveResult(String path, DrawResult r) =>
      File('$path.json').writeAsString(jsonEncode(r.toJson()));

  Future<DrawResult?> result(String path) async {
    final f = File('$path.json');
    if (!await f.exists()) return null;
    return DrawResult.fromJson(
      jsonDecode(await f.readAsString()) as Map<String, dynamic>,
    );
  }
}

final repStore = RepStore();
