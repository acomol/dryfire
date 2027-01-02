import 'click_detector.dart';

/// Профиль оружия. Хранится только на телефоне.
class Firearm {
  const Firearm(this.name, {this.threshold});
  final String name;

  /// null: звук ещё не настроен, действует общий порог.
  final double? threshold;

  double get effectiveThreshold => threshold ?? defaultThreshold;

  Map<String, dynamic> toJson() => {'name': name, 'threshold': threshold};

  factory Firearm.fromJson(Map<String, dynamic> j) => Firearm(
    j['name'] as String,
    threshold: (j['threshold'] as num?)?.toDouble(),
  );
}
