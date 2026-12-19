import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../models/device_state.dart';
import '../state/smart_home_controller.dart';

class OverviewScreen extends StatelessWidget {
  final VoidCallback? onOpenModeTab;
  final VoidCallback? onOpenControlsTab;

  const OverviewScreen({
    super.key,
    this.onOpenModeTab,
    this.onOpenControlsTab,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<SmartHomeController>();
    final s = ctrl.snapshot;
    final locked = s.mode == ControlMode.auto;
    final timeStr = s.updatedAt != null
        ? DateFormat('HH:mm').format(s.updatedAt!)
        : '--:--';
    final esp32Online = ctrl.esp32Status == 'online';
    final esp32Unknown = ctrl.esp32Status == 'unknown';
    return RefreshIndicator(
      color: AppTheme.surfaceActive,
      onRefresh: ctrl.refreshState,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: const Icon(Icons.home_outlined, color: AppTheme.textPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Main Room',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${locked ? "AUTO" : "MANUAL"} · Sync $timeStr',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpenModeTab,
                icon: const Icon(Icons.settings_outlined, color: AppTheme.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
  padding: const EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 12,
  ),
  decoration: BoxDecoration(
    color: AppTheme.surface,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppTheme.border),
  ),
  child: Row(
    children: [
      Icon(
        Icons.circle,
        size: 11,
        color: esp32Online
            ? Colors.green
            : esp32Unknown
                ? Colors.orange
                : Colors.red,
      ),
      const SizedBox(width: 10),
      const Text(
        'ESP32 Device',
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      const Spacer(),
      Text(
        esp32Online
            ? 'Online'
            : esp32Unknown
                ? 'Waiting'
                : 'Offline',
        style: TextStyle(
          color: esp32Online
              ? Colors.green
              : esp32Unknown
                  ? Colors.orange
                  : Colors.red,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  ),
),
const SizedBox(height: 16),
          Container(
            
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.border),
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppTheme.surface,
                  AppTheme.accent.withValues(alpha: 0.22),
                ],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Climate & Humidity',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${s.temperatureC?.toStringAsFixed(1) ?? '--'}°C',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'Humidity ${s.humidityPct?.toStringAsFixed(0) ?? '--'}%',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppTheme.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.bolt_rounded, color: AppTheme.textPrimary, size: 30),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Devices',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              TextButton(
                onPressed: onOpenControlsTab,
                child: const Text('Fine control'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.96,
            children: [
              _DeviceCard(
                title: 'Lighting',
                subtitle: 'Main lamp',
                icon: Icons.lightbulb_outline,
                active: s.lightOn,
                locked: locked,
                stateLabel: s.lightOn ? 'On' : 'Off',
                onToggle: (v) => ctrl.setLight(v),
              ),
              _DeviceCard(
                title: 'Fan Air',
                subtitle: 'Level ${s.fanLevel}',
                icon: Icons.air,
                active: s.fanLevel > 0,
                locked: locked,
                stateLabel: s.fanLevel > 0 ? 'On' : 'Off',
                onToggle: (v) => ctrl.setFanLevel(v ? 1 : 0),
              ),
              _DeviceCard(
                title: 'Front Door',
                subtitle: 'Smart lock',
                icon: Icons.door_front_door_outlined,
                active: s.doorOpen,
                locked: locked,
                stateLabel: s.doorOpen ? 'Open' : 'Close',
                onToggle: (v) => ctrl.setDoorOpen(v),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool active;
  final bool locked;
  final String stateLabel;
  final ValueChanged<bool> onToggle;

  const _DeviceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.active,
    required this.locked,
    required this.stateLabel,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = active ? AppTheme.surfaceActive : AppTheme.surface;
    final fgColor = active ? Colors.white : AppTheme.textPrimary;
    final subColor = active ? Colors.white70 : AppTheme.textMuted;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: active ? AppTheme.surfaceActive : AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: fgColor, size: 24),
              if (locked)
                Icon(Icons.lock_outline, size: 16, color: subColor),
            ],
          ),
          const Spacer(),
          Text(
            title,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor),
          ),
          const SizedBox(height: 2),
          Text(
            locked ? '$subtitle · AUTO' : subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: subColor),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                stateLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                ),
              ),
              Transform.scale(
                scale: 0.85,
                child: Switch(
                  value: active,
                  activeThumbColor: AppTheme.surfaceActive,
                  activeTrackColor: Colors.white,
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: AppTheme.border,
                  onChanged: locked ? null : onToggle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}