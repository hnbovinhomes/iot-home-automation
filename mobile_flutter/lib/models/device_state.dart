enum ControlMode { auto, manual }

class SmartHomeSnapshot {
  final ControlMode mode;
  final double? temperatureC;
  final double? humidityPct;
  final bool lightOn;
  final int fanLevel;
  final bool doorOpen;
  final bool buzzerOn;
  final DateTime? updatedAt;

  const SmartHomeSnapshot({
    required this.mode,
    required this.temperatureC,
    required this.humidityPct,
    required this.lightOn,
    required this.fanLevel,
    required this.doorOpen,
    required this.buzzerOn,
    this.updatedAt,
  });

  factory SmartHomeSnapshot.initial() => const SmartHomeSnapshot(
        mode: ControlMode.manual,
        temperatureC: null,
        humidityPct: null,
        lightOn: false,
        fanLevel: 0,
        doorOpen: false,
        buzzerOn: false,
      );

  SmartHomeSnapshot copyWith({
    ControlMode? mode,
    double? temperatureC,
    double? humidityPct,
    bool? lightOn,
    int? fanLevel,
    bool? doorOpen,
    bool? buzzerOn,
    DateTime? updatedAt,
  }) => SmartHomeSnapshot(
        mode: mode ?? this.mode,
        temperatureC: temperatureC ?? this.temperatureC,
        humidityPct: humidityPct ?? this.humidityPct,
        lightOn: lightOn ?? this.lightOn,
        fanLevel: fanLevel ?? this.fanLevel,
        doorOpen: doorOpen ?? this.doorOpen,
        buzzerOn: buzzerOn ?? this.buzzerOn,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  static bool _isOn(dynamic value) =>
      value == true || value == 1 ||
      ['ON', 'OPEN', 'TRUE', '1'].contains(value?.toString().toUpperCase());

  static int _fan(dynamic value) {
    if (_isOn(value)) return 1;
    return ((int.tryParse(value?.toString() ?? '') ?? 0).clamp(0, 3));
  }


  factory SmartHomeSnapshot.fromJson(Map<String, dynamic> json) {
    final sensors = (json['sensors'] as Map?)?.cast<String, dynamic>() ?? json;
    final devices = (json['devices'] as Map?)?.cast<String, dynamic>() ?? json;
    final modeStr = (json['mode'] ?? 'MANUAL').toString().toUpperCase();
    return SmartHomeSnapshot(
      mode: modeStr == 'AUTO' ? ControlMode.auto : ControlMode.manual,
      temperatureC: (sensors['temperature'] as num?)?.toDouble(),
      humidityPct: (sensors['humidity'] as num?)?.toDouble(),
      lightOn: _isOn(devices['light']),
      fanLevel: _fan(devices['fan']),
      doorOpen: _isOn(devices['door']),
      buzzerOn: _isOn(devices['buzzer']),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }
}
