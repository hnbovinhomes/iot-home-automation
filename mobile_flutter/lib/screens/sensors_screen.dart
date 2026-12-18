import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../state/smart_home_controller.dart';
import '../widgets/sensor_card.dart';

class SensorsScreen extends StatelessWidget {
  const SensorsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<SmartHomeController>();
    final s = ctrl.snapshot;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: SensorCard(
                label: 'Nhiệt độ',
                valueText: s.temperatureC != null
                    ? '${s.temperatureC!.toStringAsFixed(1)} °C'
                    : '-- °C',
                icon: Icons.thermostat,
                accent: AppTheme.accentAmber,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SensorCard(
                label: 'Độ ẩm',
                valueText: s.humidityPct != null
                    ? '${s.humidityPct!.toStringAsFixed(0)} %'
                    : '-- %',
                icon: Icons.water_drop,
                accent: AppTheme.accentCyan,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('Lịch sử cập nhật gần nhất',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ...ctrl.history.map(
          (item) => Card(
            child: ListTile(
              dense: true,
              title: Text(
                '${item.temperatureC?.toStringAsFixed(1) ?? '--'} °C  ·  '
                '${item.humidityPct?.toStringAsFixed(0) ?? '--'} %',
              ),
              trailing: Text(DateFormat('HH:mm:ss').format(item.updatedAt)),
            ),
          ),
        ),
      ],
    );
  }
}