import 'package:flutter/material.dart';
import '../core/network/connection_state.dart';
import '../core/theme/app_theme.dart';

class ConnectionBanner extends StatelessWidget {
  final NetworkStatus status;
  final bool demoFallback;
  final VoidCallback onRetry;

  const ConnectionBanner({
    super.key,
    required this.status,
    required this.demoFallback,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (status == NetworkStatus.connected) return const SizedBox.shrink();

    final isReconnecting = status == NetworkStatus.reconnecting;
    final color = isReconnecting ? AppTheme.accentAmber : AppTheme.accentDanger;
    final text = isReconnecting
        ? 'Đang kết nối lại Socket.IO...'
        : demoFallback
            ? 'Mất kết nối Backend (đang giữ UI cục bộ để test)'
            : 'Mất kết nối Backend — lệnh sẽ rollback';

    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.18),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(
            isReconnecting ? Icons.sync : Icons.wifi_off,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}