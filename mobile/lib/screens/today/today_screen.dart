import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/task_insights.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand.dart';
import '../../widgets/section_label.dart';
import '../../widgets/task_tile.dart';
import '../../widgets/tasks_gate.dart';
import '../onboarding/onboarding_tour.dart';
import '../task/task_form_screen.dart';

String greetingFor(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 17
        ? 'Good afternoon'
        : 'Good evening';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: BrandHeader(
        newTaskKey: TourTargets.of(context, TourTarget.newTask),
        onNewTask: () =>
            TaskFormScreen.open(context, initialDate: DateTime.now()),
      ),
      body: TasksGate(
        builder: (context, tasks) {
          final now = DateTime.now();
          final plan = DayPlan(tasksDueOn(tasks, now),
              capacityMinutes: user?.dailyCapacityMinutes ?? 0);
          final overdue = overdueFromEarlierDays(tasks, now);
          final open = plan.tasks.where((t) => !t.isCompleted).toList();
          final done = plan.tasks.where((t) => t.isCompleted).toList();
          final theme = Theme.of(context);

          return RefreshIndicator(
            onRefresh: () => refreshTasks(context),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                TourAnchor(
                  target: TourTarget.progress,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          MaterialLocalizations.of(context).formatFullDate(now),
                          style: theme.textTheme.labelMedium),
                      const SizedBox(height: 4),
                      Semantics(
                        header: true,
                        child: Text(
                            '${greetingFor(now)}, ${user?.firstName ?? 'there'}.',
                            style: theme.textTheme.displaySmall),
                      ),
                      const SizedBox(height: 16),
                      _ProgressStrip(plan),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                TourAnchor(
                    target: TourTarget.capacity, child: _CapacityCard(plan)),
                if (overdue.isNotEmpty) ...[
                  SectionLabel('Overdue from earlier days · ${overdue.length}',
                      color: AppColors.danger),
                  ...taskTiles(overdue, showDate: true),
                ],
                SectionLabel(
                  'Up next',
                  trailing: open.isEmpty
                      ? null
                      : Text('${open.length} left',
                          style: theme.textTheme.labelMedium),
                ),
                if (plan.tasks.isEmpty)
                  _InlineEmpty(
                    message: 'Nothing planned for today yet.',
                    actionLabel: 'Plan a task',
                    onAction: () =>
                        TaskFormScreen.open(context, initialDate: now),
                  )
                else if (open.isEmpty)
                  const _InlineEmpty(
                      message:
                          'Everything planned for today is done. Nice pace.')
                else
                  ...taskTiles(open),
                if (done.isNotEmpty) ...[
                  SectionLabel('Done · ${done.length}'),
                  ...taskTiles(done),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// "2 of 6 tasks done · 45m completed" with a thin progress bar (Stitch progress strip).
class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip(this.plan);

  final DayPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = '${(plan.completionRatio * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                plan.tasks.isEmpty
                    ? 'No tasks due today'
                    : '${plan.completedCount} of ${plan.tasks.length} done · ${formatMinutes(plan.completedMinutes)} completed',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(width: 12),
            Text(percent,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: AppColors.accent)),
          ],
        ),
        const SizedBox(height: 8),
        PaceBar(
            value: plan.completionRatio,
            semanticsLabel: 'Daily completion $percent'),
      ],
    );
  }
}

/// Planned time against daily capacity, with what is done and what is left.
class _CapacityCard extends StatelessWidget {
  const _CapacityCard(this.plan);

  final DayPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final capacity = plan.capacityMinutes;
    final planned = plan.plannedMinutes;
    final over = plan.remainingMinutes < 0;
    final scale = planned > capacity ? planned : capacity;
    double share(int minutes) => scale == 0 ? 0 : minutes / scale;

    final (badge, badgeColor, badgeBackground) = switch (plan) {
      _ when capacity == 0 => (
          'No capacity set',
          AppColors.inkMuted,
          AppColors.surfaceMuted
        ),
      _ when over => (
          'Over capacity',
          AppColors.warning,
          AppColors.warningSoft
        ),
      _ when planned == 0 => (
          'Open day',
          AppColors.accent,
          AppColors.accentSoft
        ),
      _ when plan.loadRatio >= 0.85 => (
          'Nearly full',
          AppColors.warning,
          AppColors.warningSoft
        ),
      _ => ('Balanced pace', AppColors.success, AppColors.successSoft),
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Daily capacity',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: AppColors.inkMuted)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBackground,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(badge,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: badgeColor)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            container: true,
            label:
                '${formatMinutes(planned)} planned of ${formatMinutes(capacity)} capacity. '
                '${over ? 'Over by' : 'Remaining'} ${formatMinutes(plan.remainingMinutes.abs())}.',
            excludeSemantics: true,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: formatMinutes(planned),
                                style: theme.textTheme.displaySmall),
                            TextSpan(
                                text: '  planned',
                                style: theme.textTheme.bodySmall),
                          ]),
                        ),
                        const SizedBox(height: 4),
                        Text('of ${formatMinutes(capacity)} capacity',
                            style: theme.textTheme.labelMedium),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 24),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(formatMinutes(plan.remainingMinutes.abs()),
                          style: theme.textTheme.headlineSmall?.copyWith(
                              color:
                                  over ? AppColors.warning : AppColors.accent)),
                      const SizedBox(height: 4),
                      Text(over ? 'over capacity' : 'remaining',
                          style: theme.textTheme.labelSmall),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ExcludeSemantics(
            child: _LoadBar(
              done: share(plan.completedMinutes),
              planned: share(planned),
              capacityMark: over ? share(capacity) : null,
            ),
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Row(
              children: [
                Text('0h', style: theme.textTheme.labelSmall),
                const Spacer(),
                Text(formatMinutes(scale), style: theme.textTheme.labelSmall),
              ],
            ),
          ),
          if (over) ...[
            const SizedBox(height: 12),
            Text(
              'More is planned than your day can hold. Consider moving something.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    _Legend(
                        color: AppColors.accent,
                        label: '${formatMinutes(plan.completedMinutes)} done'),
                    _Legend(
                        color: AppColors.cobaltSoft,
                        border: AppColors.cobalt,
                        label:
                            '${formatMinutes(planned - plan.completedMinutes)} left'),
                  ],
                ),
              ),
              if (capacity > 0)
                Text('${(plan.loadRatio * 100).round()}% used',
                    style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.ink, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Track with done work (accent), the rest of the plan (soft cobalt) and, when over,
/// a tick where capacity ends.
class _LoadBar extends StatelessWidget {
  const _LoadBar(
      {required this.done, required this.planned, this.capacityMark});

  final double done;
  final double planned;
  final double? capacityMark;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      return Container(
        height: 10,
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: w * planned.clamp(0, 1),
                child: const ColoredBox(color: AppColors.cobaltSoft)),
            Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: w * done.clamp(0, 1),
                child: const ColoredBox(color: AppColors.accent)),
            if (capacityMark != null)
              Positioned(
                  left: (w * capacityMark!).clamp(0, w - 2),
                  top: 0,
                  bottom: 0,
                  width: 2,
                  child: const ColoredBox(color: AppColors.ink)),
          ],
        ),
      );
    });
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.border});

  final Color color;
  final Color? border;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
              border: border == null ? null : Border.all(color: border!),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
              child:
                  Text(label, style: Theme.of(context).textTheme.labelSmall)),
        ],
      );
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
              child:
                  Text(message, style: Theme.of(context).textTheme.bodyMedium)),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}
