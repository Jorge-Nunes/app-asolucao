import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/services/alerts_badge_service.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/features/alerts/alerts_screen.dart';
import 'package:traccar_manager/features/dashboard/dashboard_screen.dart';
import 'package:traccar_manager/features/history/route_replay_screen.dart';
import 'package:traccar_manager/features/map/live_map_screen.dart';
import 'package:traccar_manager/features/vehicles/vehicles_list_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = AppNavigationController.instance.tab;
  int _lastUnread = AppNavigationController.instance.alertsUnread;

  static const _items = [
    _NavItem(
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
      label: 'Painel',
    ),
    _NavItem(icon: Icons.map_outlined, activeIcon: Icons.map, label: 'Mapa'),
    _NavItem(
      icon: Icons.directions_car_outlined,
      activeIcon: Icons.directions_car,
      label: 'Frota',
    ),
    _NavItem(
      icon: Icons.route_outlined,
      activeIcon: Icons.route,
      label: 'Trajetos',
    ),
    _NavItem(
      icon: Icons.notifications_none_rounded,
      activeIcon: Icons.notifications_rounded,
      label: 'Alertas',
    ),
  ];

  static const _screens = [
    DashboardScreen(),
    LiveMapScreen(),
    VehiclesListScreen(),
    RouteReplayScreen(),
    AlertsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    AppNavigationController.instance.addListener(_onNavigationChanged);
    unawaited(AlertsBadgeService.instance.initialize());
  }

  @override
  void dispose() {
    AppNavigationController.instance.removeListener(_onNavigationChanged);
    super.dispose();
  }

  void _onNavigationChanged() {
    if (!mounted) return;
    final controller = AppNavigationController.instance;
    final tab = controller.tab;
    final unread = controller.alertsUnread;
    if (tab == _currentIndex && unread == _lastUnread) return;
    final enteredAlerts =
        tab == AppNavigationController.alertsTab && tab != _currentIndex;
    setState(() {
      _currentIndex = tab;
      _lastUnread = unread;
    });
    if (enteredAlerts) {
      unawaited(AlertsBadgeService.instance.markSeen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(tokens),
      child: Scaffold(
        backgroundColor: tokens.background,
        body: IndexedStack(index: _currentIndex, children: _screens),
        bottomNavigationBar: _buildNavigationBar(tokens),
      ),
    );
  }

  Widget _buildNavigationBar(AppTokens tokens) {
    return Container(
      color: tokens.background,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.sm,
            4,
            AppSpace.sm,
            AppSpace.xs,
          ),
          child: AppGlass(
            padding: const EdgeInsets.all(4),
            radius: 26,
            shadow: true,
            child: SizedBox(
              height: 58,
              child: Row(
                children: List.generate(_items.length, (index) {
                  final item = _items[index];
                  final selected = index == _currentIndex;
                  return Expanded(
                    child: Semantics(
                      selected: selected,
                      label:
                          item.label +
                          (index == AppNavigationController.alertsTab &&
                                  _lastUnread > 0
                              ? ', $_lastUnread não lidos'
                              : ''),
                      button: true,
                      child: AppPressable(
                        onTap: () => _selectTab(index),
                        scale: 0.97,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AnimatedContainer(
                                  duration: AppMotion.fast,
                                  curve: AppMotion.easeOut,
                                  width: 38,
                                  height: 27,
                                  decoration: BoxDecoration(
                                    color:
                                        selected
                                            ? tokens.brandSoft
                                            : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(
                                    selected ? item.activeIcon : item.icon,
                                    size: 20,
                                    color:
                                        selected
                                            ? tokens.text
                                            : tokens.textTertiary,
                                  ),
                                ),
                                if (index ==
                                        AppNavigationController.alertsTab &&
                                    _lastUnread > 0)
                                  Positioned(
                                    right: -3,
                                    top: -4,
                                    child: ExcludeSemantics(
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minWidth: 15,
                                          minHeight: 15,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tokens.critical,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: tokens.background,
                                            width: 1.5,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          _lastUnread > 9
                                              ? '9+'
                                              : '$_lastUnread',
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontFamily: AppType.sans,
                                            fontSize: 8.5,
                                            height: 1.1,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppType.sans,
                                fontSize: 10.5,
                                height: 1.2,
                                fontWeight:
                                    selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                letterSpacing: 0.1,
                                color:
                                    selected
                                        ? tokens.text
                                        : tokens.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            AnimatedContainer(
                              duration: AppMotion.fast,
                              width: selected ? 12 : 0,
                              height: 2,
                              decoration: BoxDecoration(
                                color: tokens.brand,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    AppHaptics.select();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (index == AppNavigationController.alertsTab) {
      AppNavigationController.instance.clearAlertsDeviceFilter();
      unawaited(AlertsBadgeService.instance.markSeen());
    }
    setState(() {
      _currentIndex = index;
      _lastUnread = AppNavigationController.instance.alertsUnread;
    });
    AppNavigationController.instance.selectTab(index);
  }
}

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}
