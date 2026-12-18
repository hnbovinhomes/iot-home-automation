import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class DeviceTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool active;
  final bool disabled;
  final Widget? trailing;
  final VoidCallback? onTap;

  const DeviceTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.active,
    this.disabled = false,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = active ? AppTheme.accentCyan : Colors.white54;
    return Card(
      child: ListTile(
        enabled: !disabled,
        onTap: disabled ? null : onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: tint),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          disabled ? '$subtitle · Đang ở AUTO' : subtitle,
          style: const TextStyle(fontSize: 13),
        ),
        trailing: trailing,
      ),
    );
  }
}