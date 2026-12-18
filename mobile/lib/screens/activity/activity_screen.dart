import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/task_insights.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/brand.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_label.dart';
import '../../widgets/tasks_gate.dart';
import '../onboarding/onboarding_tour.dart';
import '../task/task_detail_screen.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BrandHeader(),
      body: TasksGate(
        builder: (context, tasks) {
          if (tasks.isEmpty) {
            return const TourAnchor(
              target: TourTarget.activity,
              child: EmptyState(
                icon: Icons.bar_chart_outlined,
                title: 'No activity yet',
                message:
                    'Complete a few tasks and your pace will show up here.',
              ),
            );
          }
          final summary = ActivitySummary.from(tasks, DateTime.now());
          final theme = Theme.of(context);

          return RefreshIndicator(
            onRefresh: () => refreshTasks(context),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Semantics(
                  header: true,
                  child: Text('Activity', style: theme.textTheme.displaySmall),
                ),
                const SizedBox(height: 4),
                Text('A quiet look at your pace and progress.',
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: 20),
                TourAnchor(
                  target: TourTarget.activity,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              _Stat(
                                  label: 'Completed',
                                  value: '${summary.completed}'),
                              const VerticalDivider(width: 1),
                              _Stat(
                                  label: 'Pending',
                                  value: '${summary.pending}'),
                            ],
                          ),
                        ),
                        const Divider(),
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              _Stat(
                                label: 'Overdue',
                                value: '${summary.overdue}',
                                color: summary.overdue > 0
                                    ? AppColors.danger
                                    : null,
                              ),
                              const VerticalDivider(width: 1),
                              _Stat(
                                  label: 'Completion rate',
                                  value:
                                      '${(summary.completionRate * 100).round()}%'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SectionLabel(
                  'Last 7 days',
                  top: 32,
                  trailing: Text('${summary.completedLastSevenDays} completed',
                      style: theme.textTheme.labelMedium),
                ),
                const SizedBox(height: 8),
                _WeeklyBars(days: summary.lastSevenDays),
                const SectionLabel('Time invested', top: 32),
                Row(
                  children: [
                    _Stat(
                        inCard: false,
                        label: 'Last 7 days',
                        value: formatMinutes(summary.minutesLastSevenDays)),
                    _Stat(
                        inCard: false,
                        label: 'All time',
                        value: formatMinutes(summary.minutesAllTime)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Based on the estimated duration of each completed task.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.inkMuted),
                ),
                const SectionLabel('Recent accomplishments', top: 32),
                if (summary.recent.isEmpty)
                  Text(
                      'Nothing completed yet. Your finished tasks will collect here.',
                      style: theme.textTheme.bodyMedium)
                else
                  for (var i = 0; i < summary.recent.length; i++) ...[
                    if (i > 0) const Divider(indent: 40),
                    ListTile(
                      leading: const Icon(Icons.check_circle,
                          color: AppColors.accent),
                      title: Text(summary.recent[i].title),
                      subtitle: Text(
                        [
                          relativeDayLabel(
                              context, summary.recent[i].completedAt!),
                          formatMinutes(summary.recent[i].estimatedMinutes),
                          summary.recent[i].category,
                        ].join(' · '),
                      ),
                      onTap: () =>
                          TaskDetailScreen.open(context, summary.recent[i].id),
                    ),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(
      {required this.label,
      required this.value,
      this.color,
      this.inCard = true});

  final String label;
  final String value;
  final Color? color;
  final bool inCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Padding(
        padding: inCard
            ? const EdgeInsets.all(16)
            : const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value,
                style: theme.textTheme.headlineMedium
                    ?.copyWith(color: color ?? AppColors.ink)),
          ],
        ),
      ),
    );
  }
}

/// Completed tasks per day, single series: one accent color, no legend, value labels only on
/// today's bar and the peak, exact numbers in each bar's tooltip and screen-reader label.
class _WeeklyBars extends StatelessWidget {
  const _WeeklyBars({required this.days});

  final List<DayActivity> days;

  static const _plotHeight = 120.0;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final peak =
        days.fold(0, (max, d) => d.completed > max ? d.completed : max);
    if (peak == 0) {
      return Text('No tasks completed in the last 7 days.',
          style: theme.textTheme.bodyMedium);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < days.length; i++)
          Expanded(
            child: Tooltip(
              triggerMode: TooltipTriggerMode.tap,
              message:
                  '${days[i].completed} completed · ${localizations.formatMediumDate(days[i].day)}',
              child: Semantics(
                label:
                    '${localizations.formatFullDate(days[i].day)}: ${days[i].completed} completed',
                excludeSemantics: true,
                child: Column(
                  children: [
                    SizedBox(
                      height: _plotHeight + 20,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (days[i].completed > 0 &&
                              (days[i].completed == peak ||
                                  i == days.length - 1))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('${days[i].completed}',
                                  style: theme.textTheme.labelMedium),
                            ),
                          Container(
                            height: _plotHeight * days[i].completed / peak,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(4)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Text(
                      localizations.narrowWeekdays[days[i].day.weekday % 7],
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: i == days.length - 1
                            ? AppColors.ink
                            : AppColors.inkFaint,
                        fontWeight:
                            i == days.length - 1 ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
