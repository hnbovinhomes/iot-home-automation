import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/device_state.dart';
import '../state/smart_home_controller.dart';

class ModeScreen extends StatelessWidget {
  const ModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<SmartHomeController>();
    final isAuto = ctrl.snapshot.mode == ControlMode.auto;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Chế độ vận hành',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text(
                  'AUTO: Hệ thống tự phản hồi theo cảm biến.\n'
                  'MANUAL: Điều khiển trực tiếp đèn, quạt, cửa, rèm từ iPhone.',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                SegmentedButton<ControlMode>(
                  segments: const [
                    ButtonSegment(value: ControlMode.manual, label: Text('MANUAL')),
                    ButtonSegment(value: ControlMode.auto, label: Text('AUTO')),
                  ],
                  selected: {ctrl.snapshot.mode},
                  onSelectionChanged: (set) => ctrl.setMode(set.first),
                ),
                const SizedBox(height: 8),
                Text('Trạng thái hiện tại: ${isAuto ? "AUTO" : "MANUAL"}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            title: const Text('Giữ UI khi mất kết nối (Demo fallback)'),
            subtitle: const Text('Tắt khi test rollback lỗi thực tế từ Backend'),
            value: ctrl.demoFallbackMode,
            onChanged: ctrl.toggleDemoFallback,
          ),
        ),
      ],
    );
  }
}