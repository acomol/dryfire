import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/click_detector.dart';
import '../core/firearm.dart';

/// Профили оружия в закрытой папке приложения.
class FirearmStore extends ChangeNotifier {
  List<Firearm> all = [];
  int? _selected;

  Firearm? get current => _selected == null ? null : all[_selected!];
  double get threshold => current?.effectiveThreshold ?? defaultThreshold;

  Future<File> _file() async =>
      File('${(await getApplicationDocumentsDirectory()).path}/firearms.json');

  Future<void> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      all = [
        for (final a in j['all'] as List<dynamic>)
          Firearm.fromJson(a as Map<String, dynamic>),
      ];
      final s = j['selected'] as int?;
      _selected = s != null && s < all.length ? s : null;
      notifyListeners();
    } catch (_) {
      // Испорченный файл не должен мешать запуску: профиль можно создать снова.
    }
  }

  Future<void> _save() async {
    notifyListeners();
    await (await _file()).writeAsString(
      jsonEncode({
        'all': [for (final a in all) a.toJson()],
        'selected': _selected,
      }),
    );
  }

  Future<void> add(String name) {
    all = [...all, Firearm(name)];
    _selected = all.length - 1;
    return _save();
  }

  Future<void> select(Firearm f) {
    _selected = all.indexOf(f);
    return _save();
  }

  Future<void> remove(Firearm f) {
    final now = current;
    all = [...all]..remove(f);
    _selected = now == null || now == f ? null : all.indexOf(now);
    return _save();
  }

  Future<void> setThreshold(Firearm f, double value) {
    all = [for (final a in all) a == f ? Firearm(f.name, threshold: value) : a];
    return _save();
  }
}

final firearmStore = FirearmStore();
