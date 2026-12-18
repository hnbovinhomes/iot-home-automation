class SensorReading {
  final double? temperatureC;
  final double? humidityPct;
  final DateTime updatedAt;

  const SensorReading({
    this.temperatureC,
    this.humidityPct,
    required this.updatedAt,
  });

  factory SensorReading.fromJson(Map<String, dynamic> json) {
    return SensorReading(
      temperatureC: (json['temperature'] as num?)?.toDouble(),
      humidityPct: (json['humidity'] as num?)?.toDouble(),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}