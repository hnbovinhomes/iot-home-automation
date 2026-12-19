import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../models/device_state.dart';
import '../state/smart_home_controller.dart';

class ControlsScreen extends StatelessWidget {
  const ControlsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<SmartHomeController>();
    final s = ctrl.snapshot;
    final locked = s.mode == ControlMode.auto;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        const Text(
          'Fine Controls',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          locked ? 'Đang khóa theo chế độ AUTO' : 'Điều khiển quạt',
          style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fan'),
                subtitle: Text(s.fanLevel > 0 ? 'Đang bật' : 'Đang tắt'),
                value: s.fanLevel > 0,
                onChanged: locked ? null : (value) => ctrl.setFanLevel(value ? 1 : 0),
              ),
            ],
          ),
        ),
      ],
    );
  }
}