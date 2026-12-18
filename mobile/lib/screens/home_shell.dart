import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';
import 'activity/activity_screen.dart';
import 'onboarding/onboarding_tour.dart';
import 'planner/planner_screen.dart';
import 'profile/profile_screen.dart';
import 'today/today_screen.dart';

/// Signed-in shell: bottom navigation between the four main areas, plus the guided tour
/// drawn over the real screens when [AuthProvider.showTour] is on.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _targets = {
    for (final t in TourTarget.values) t: GlobalKey(debugLabel: t.name),
  };

  static const _screens = [
    TodayScreen(),
    PlannerScreen(),
    ActivityScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final showTour = context.select<AuthProvider, bool>((a) => a.showTour);
    return TourTargets(
      keys: _targets,
      child: Stack(
        children: [
          Scaffold(
            body: IndexedStack(index: _index, children: _screens),
            bottomNavigationBar: _NavBar(
              index: _index,
              onSelect: (i) => setState(() => _index = i),
            ),
          ),
          if (showTour)
            Positioned.fill(
              child: OnboardingTour(
                onShowTab: (i) => setState(() => _index = i),
                onDone: () => context.read<AuthProvider>().completeTour(),
              ),
            ),
        ],
      ),
    );
  }
}

const _destinations = [
  (Icons.today_outlined, Icons.today, 'Today'),
  (Icons.calendar_month_outlined, Icons.calendar_month, 'Planner'),
  (Icons.bar_chart_outlined, Icons.bar_chart, 'Activity'),
  (Icons.person_outline, Icons.person, 'Profile'),
];

/// Stitch bottom navigation: white bar, hairline on top, a short accent line over the
/// active tab instead of a pill.
class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < _destinations.length; i++)
                Expanded(
                  child: Builder(builder: (context) {
                    final (icon, activeIcon, label) = _destinations[i];
                    final active = i == index;
                    final color =
                        active ? AppColors.accent : AppColors.inkMuted;
                    return Semantics(
                      button: true,
                      selected: active,
                      label: '$label\nTab ${i + 1} of ${_destinations.length}',
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: () => onSelect(i),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: 0,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 32,
                                height: 2,
                                decoration: BoxDecoration(
                                  color: active
                                      ? AppColors.accent
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(active ? activeIcon : icon,
                                    size: 22, color: color),
                                const SizedBox(height: 4),
                                // One line even with large text: shrink rather than wrap.
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: color,
                                      fontWeight: active
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
