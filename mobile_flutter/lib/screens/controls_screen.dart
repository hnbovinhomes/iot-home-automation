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
          locked ? 'Đang khóa theo chế độ AUTO' : 'Điều chỉnh mức quạt, cửa và rèm',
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Fan Speed', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(
                    'Level ${s.fanLevel}',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: List.generate(4, (level) {
                  final selected = s.fanLevel == level;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: level < 3 ? 8 : 0),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          elevation: 0,
                          backgroundColor: selected ? AppTheme.surfaceActive : AppTheme.bg,
                          foregroundColor: selected ? Colors.white : AppTheme.textPrimary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: locked ? null : () => ctrl.setFanLevel(level),
                        child: Text(level == 0 ? 'Off' : '$level'),
                      ),
                    ),
                  );
                }),
              ),
              const Divider(height: 28, color: AppTheme.border),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Curtain Position', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(
                    '${s.curtainPct}%',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Slider(
                activeColor: AppTheme.surfaceActive,
                inactiveColor: AppTheme.border,
                value: s.curtainPct.toDouble(),
                min: 0,
                max: 100,
                divisions: 10,
                onChanged: locked ? null : (v) => ctrl.setCurtainPct(v.round()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}