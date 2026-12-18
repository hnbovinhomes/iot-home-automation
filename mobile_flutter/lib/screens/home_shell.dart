import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../state/smart_home_controller.dart';
import '../widgets/connection_banner.dart';
import 'controls_screen.dart';
import 'mode_screen.dart';
import 'overview_screen.dart';
import 'sensors_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<SmartHomeController>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ctrl.lastError != null && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(ctrl.lastError!)));
        ctrl.clearError();
      }
    });

    final screens = [
      OverviewScreen(
        onOpenModeTab: () => setState(() => _index = 3),
        onOpenControlsTab: () => setState(() => _index = 1),
      ),
      const ControlsScreen(),
      const SensorsScreen(),
      const ModeScreen(),
    ];

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            ConnectionBanner(
              status: ctrl.networkStatus,
              demoFallback: ctrl.demoFallbackMode,
              onRetry: ctrl.refreshState,
            ),
            Expanded(child: screens[_index]),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          border: Border(top: BorderSide(color: AppTheme.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavIcon(
                  icon: Icons.home_outlined,
                  active: _index == 0,
                  onTap: () => setState(() => _index = 0),
                ),
                _NavIcon(
                  icon: Icons.tune_rounded,
                  active: _index == 1,
                  onTap: () => setState(() => _index = 1),
                ),
                GestureDetector(
                  onTap: () => setState(() => _index = 1),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppTheme.surfaceActive,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.add, color: Colors.white),
                  ),
                ),
                _NavIcon(
                  icon: Icons.sensors_outlined,
                  active: _index == 2,
                  onTap: () => setState(() => _index = 2),
                ),
                _NavIcon(
                  icon: Icons.auto_mode_outlined,
                  active: _index == 3,
                  onTap: () => setState(() => _index = 3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _NavIcon({required this.icon, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(
        icon,
        color: active ? AppTheme.surfaceActive : AppTheme.textMuted,
      ),
    );
  }
}