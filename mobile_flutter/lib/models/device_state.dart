enum ControlMode { auto, manual }

class SmartHomeSnapshot {
  final ControlMode mode;
  final double? temperatureC;
  final double? humidityPct;
  final bool lightOn;
  final int fanLevel; // 0..3
  final bool doorOpen;
  final int curtainPct; // 0..100
  final DateTime? updatedAt;

  const SmartHomeSnapshot({
    required this.mode,
    required this.temperatureC,
    required this.humidityPct,
    required this.lightOn,
    required this.fanLevel,
    required this.doorOpen,
    required this.curtainPct,
    this.updatedAt,
  });

  factory SmartHomeSnapshot.initial() => const SmartHomeSnapshot(
        mode: ControlMode.manual,
        temperatureC: 28.5,
        humidityPct: 64.0,
        lightOn: false,
        fanLevel: 0,
        doorOpen: false,
        curtainPct: 0,
        updatedAt: null,
      );

  SmartHomeSnapshot copyWith({
    ControlMode? mode,
    double? temperatureC,
    double? humidityPct,
    bool? lightOn,
    int? fanLevel,
    bool? doorOpen,
    int? curtainPct,
    DateTime? updatedAt,
  }) {
    return SmartHomeSnapshot(
      mode: mode ?? this.mode,
      temperatureC: temperatureC ?? this.temperatureC,
      humidityPct: humidityPct ?? this.humidityPct,
      lightOn: lightOn ?? this.lightOn,
      fanLevel: fanLevel ?? this.fanLevel,
      doorOpen: doorOpen ?? this.doorOpen,
      curtainPct: curtainPct ?? this.curtainPct,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory SmartHomeSnapshot.fromJson(Map<String, dynamic> json) {
    final sensors = (json['sensors'] as Map<String, dynamic>?) ?? json;
    final devices = (json['devices'] as Map<String, dynamic>?) ?? json;
    final modeStr = (json['mode'] ?? 'MANUAL').toString().toUpperCase();

    return SmartHomeSnapshot(
      mode: modeStr == 'AUTO' ? ControlMode.auto : ControlMode.manual,
      temperatureC: (sensors['temperature'] as num?)?.toDouble(),
      humidityPct: (sensors['humidity'] as num?)?.toDouble(),
      lightOn: devices['light'] == true || devices['light'] == 1,
      fanLevel: ((devices['fan'] as num?)?.toInt() ?? 0).clamp(0, 3),
      doorOpen: devices['door'] == true ||
          devices['door'] == 'OPEN' ||
          devices['door'] == 1,
      curtainPct: ((devices['curtain'] as num?)?.toInt() ?? 0).clamp(0, 100),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }
}