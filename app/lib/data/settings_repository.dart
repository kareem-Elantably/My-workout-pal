import 'package:supabase_flutter/supabase_flutter.dart';

/// How weights are shown and typed. They are always stored in kg.
enum WeightUnit {
  kg,
  lb;

  static const _lbPerKg = 2.20462;

  static WeightUnit fromKey(String? key) => key == 'lb' ? lb : kg;

  /// A stored kg value in this unit, rounded to 0.1.
  num fromKg(num kg) => this == WeightUnit.kg ? kg : (kg * _lbPerKg * 10).round() / 10;

  /// A value typed in this unit, in kg.
  num toKg(num value) => this == WeightUnit.kg ? value : (value / _lbPerKg * 100).round() / 100;
}

/// The user's own settings; no row means the defaults.
class UserSettings {
  const UserSettings({
    this.notificationsOn = true,
    this.mutedTypes = const {},
    this.weightUnit = WeightUnit.kg,
    this.weightStep = 2.5,
  });

  /// Off silences every push and the phone's reminders.
  final bool notificationsOn;

  /// Notification types the user doesn't want pushed.
  final Set<String> mutedTypes;
  final WeightUnit weightUnit;

  /// The +/- step for weights, in [weightUnit]: 1 or 2.5.
  final num weightStep;

  UserSettings copyWith({bool? notificationsOn, Set<String>? mutedTypes, WeightUnit? weightUnit, num? weightStep}) => UserSettings(
        notificationsOn: notificationsOn ?? this.notificationsOn,
        mutedTypes: mutedTypes ?? this.mutedTypes,
        weightUnit: weightUnit ?? this.weightUnit,
        weightStep: weightStep ?? this.weightStep,
      );

  factory UserSettings.fromJson(Map<String, dynamic> json) => UserSettings(
        notificationsOn: json['notifications_on'] as bool? ?? true,
        mutedTypes: ((json['muted_types'] as List?) ?? const []).cast<String>().toSet(),
        weightUnit: WeightUnit.fromKey(json['weight_unit'] as String?),
        weightStep: json['weight_step'] as num? ?? 2.5,
      );
}

/// A notification type the user can mute.
class NotificationType {
  const NotificationType({required this.key, required this.nameEn, required this.nameAr});

  final String key;
  final String nameEn;
  final String nameAr;
}

class SettingsRepository {
  SettingsRepository(this._client);

  final SupabaseClient _client;

  String get _me => _client.auth.currentUser!.id;

  Future<UserSettings> load() async {
    final row = await _client.from('user_settings').select().eq('user_id', _me).maybeSingle();
    return row == null ? const UserSettings() : UserSettings.fromJson(row);
  }

  Future<void> save(UserSettings settings) => _client.from('user_settings').upsert({
        'user_id': _me,
        'notifications_on': settings.notificationsOn,
        'muted_types': settings.mutedTypes.toList()..sort(),
        'weight_unit': settings.weightUnit.name,
        'weight_step': settings.weightStep,
      });

  Future<List<NotificationType>> notificationTypes() async {
    final rows = await _client.from('notification_types').select('key, name_en, name_ar').eq('default_push', true);
    return [
      for (final row in rows)
        NotificationType(key: row['key'] as String, nameEn: row['name_en'] as String, nameAr: row['name_ar'] as String),
    ];
  }
}
