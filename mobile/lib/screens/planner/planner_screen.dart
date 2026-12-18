import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/task_insights.dart';
import '../../models/task.dart';
import '../../providers/auth_provider.dart';
import '../../services/task_service.dart' show TaskFilterStatus;
import '../../widgets/brand.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_label.dart';
import '../../widgets/task_tile.dart';
import '../../widgets/tasks_gate.dart';
import '../onboarding/onboarding_tour.dart';
import '../task/task_form_screen.dart';

const _statusFilters = <(TaskFilterStatus?, String)>[
  (null, 'All'),
  (TaskFilterStatus.pending, 'Pending'),
  (TaskFilterStatus.overdue, 'Overdue'),
  (TaskFilterStatus.completed, 'Done'),
];

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  final _search = TextEditingController();

  /// One selected date drives both views, so switching keeps it.
  DateTime _selected = dateOnly(DateTime.now());
  bool _monthView = false;
  TaskFilterStatus? _status;
  TaskPriority? _priority;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _shift(int step) => setState(() {
        if (!_monthView) {
          _selected = DateTime(
              _selected.year, _selected.month, _selected.day + 7 * step);
          return;
        }
        _selected = shiftMonth(_selected, step);
      });

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final capacity =
        context.watch<AuthProvider>().user?.dailyCapacityMinutes ?? 0;
    final isToday = isSameDay(_selected, DateTime.now());

    final unit = _monthView ? 'month' : 'week';
    return Scaffold(
      appBar: BrandHeader(
        onNewTask: () => TaskFormScreen.open(context, initialDate: _selected),
      ),
      body: TasksGate(
        builder: (context, tasks) {
          final now = DateTime.now();
          final query = _search.text.trim();
          final searching = query.isNotEmpty;
          bool passes(Task t) => matchesFilters(t,
              query: query, status: _status, priority: _priority, now: now);
          final byDay = tasksByDay(tasks);
          final dayTasks = byDay[_selected] ?? const <Task>[];
          final visible = searching
              ? sortByDue(tasks.where(passes))
              : dayTasks.where(passes).toList();

          return RefreshIndicator(
            onRefresh: () => refreshTasks(context),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Semantics(
                  header: true,
                  child: Text('Planner',
                      style: Theme.of(context).textTheme.displaySmall),
                ),
                const SizedBox(height: 4),
                Text('Shape your days without overcommitting.',
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 20),
                TourAnchor(
                  target: TourTarget.planner,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                              value: false,
                              label: Text('Week'),
                              icon: Icon(Icons.view_week_outlined, size: 18)),
                          ButtonSegment(
                              value: true,
                              label: Text('Month'),
                              icon: Icon(Icons.calendar_view_month_outlined,
                                  size: 18)),
                        ],
                        selected: {_monthView},
                        onSelectionChanged: (s) =>
                            setState(() => _monthView = s.first),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                                localizations.formatMonthYear(_selected),
                                style: Theme.of(context).textTheme.titleMedium),
                          ),
                          if (!isToday)
                            TextButton(
                              onPressed: () => setState(
                                  () => _selected = dateOnly(DateTime.now())),
                              child: const Text('Today'),
                            ),
                          IconButton(
                              tooltip: 'Previous $unit',
                              icon: const Icon(Icons.chevron_left),
                              onPressed: () => _shift(-1)),
                          IconButton(
                              tooltip: 'Next $unit',
                              icon: const Icon(Icons.chevron_right),
                              onPressed: () => _shift(1)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: const Cubic(0.2, 0, 0, 1),
                        alignment: Alignment.topCenter,
                        child: _monthView
                            ? _MonthGrid(
                                selected: _selected,
                                byDay: byDay,
                                onSelect: (day) =>
                                    setState(() => _selected = day),
                              )
                            : _WeekStrip(
                                selected: _selected,
                                byDay: byDay,
                                onSelect: (day) =>
                                    setState(() => _selected = day),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search all tasks',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: searching
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_search.clear),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (status, label) in _statusFilters) ...[
                        ChoiceChip(
                          label: Text(label),
                          selected: _status == status,
                          onSelected: (_) => setState(() => _status = status),
                        ),
                        const SizedBox(width: 8),
                      ],
                      const SizedBox(
                          height: 24, child: VerticalDivider(width: 16)),
                      for (final p in TaskPriority.values.reversed) ...[
                        FilterChip(
                          avatar: CircleAvatar(
                              radius: 4, backgroundColor: priorityColor(p)),
                          label: Text(priorityLabel(p)),
                          selected: _priority == p,
                          onSelected: (on) =>
                              setState(() => _priority = on ? p : null),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                SectionLabel(
                  searching
                      ? '${visible.length} ${visible.length == 1 ? 'result' : 'results'}'
                      : relativeDayLabel(context, _selected),
                  top: 24,
                  trailing: searching || dayTasks.isEmpty
                      ? null
                      : Text(
                          '${formatMinutes(sumMinutes(dayTasks))} of ${formatMinutes(capacity)} planned',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                ),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: EmptyState(
                      icon: searching
                          ? Icons.search_off
                          : Icons.event_available_outlined,
                      title: searching
                          ? 'No matching tasks'
                          : dayTasks.isEmpty
                              ? 'Nothing planned'
                              : 'No tasks match these filters',
                      message: searching
                          ? 'Try another word or clear the filters.'
                          : dayTasks.isEmpty
                              ? 'This day is open. Add a task to plan it.'
                              : 'Clear a filter to see the rest of this day.',
                      action: !searching && dayTasks.isEmpty
                          ? OutlinedButton(
                              onPressed: () => TaskFormScreen.open(context,
                                  initialDate: _selected),
                              child: const Text('Add task'),
                            )
                          : null,
                    ),
                  )
                else
                  ...taskTiles(visible, showDate: searching),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Tasks grouped by their local due day (computed once per build for both views).
Map<DateTime, List<Task>> tasksByDay(Iterable<Task> tasks) {
  final map = <DateTime, List<Task>>{};
  for (final t in sortByDue(tasks)) {
    if (t.dueDate != null) (map[dateOnly(t.dueDate!)] ??= []).add(t);
  }
  return map;
}

/// One rule for both views: red when something is overdue, cobalt for open tasks,
/// grey when everything that day is done, nothing when the day is empty.
({Color? color, String label}) dayIndicator(
    BuildContext context, DateTime day, List<Task> dayTasks, DateTime now) {
  final count = '${dayTasks.length} ${dayTasks.length == 1 ? 'task' : 'tasks'}';
  final date = MaterialLocalizations.of(context).formatFullDate(day);
  if (dayTasks.isEmpty) return (color: null, label: '$date, $count');
  if (dayTasks.any((t) => t.isOverdue(now))) {
    return (color: AppColors.danger, label: '$date, $count, overdue');
  }
  if (dayTasks.any((t) => !t.isCompleted)) {
    return (color: AppColors.accent, label: '$date, $count');
  }
  return (color: AppColors.outline, label: '$date, $count, all done');
}

/// Seven days starting on the locale's first weekday; dots mark days with tasks.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip(
      {required this.selected, required this.byDay, required this.onSelect});

  final DateTime selected;
  final Map<DateTime, List<Task>> byDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final firstDay = localizations.firstDayOfWeekIndex; // 0 = Sunday
    final offset = (selected.weekday % 7 - firstDay + 7) % 7;
    final now = DateTime.now();
    final theme = Theme.of(context);

    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Builder(
            builder: (context) {
              final day = DateTime(
                  selected.year, selected.month, selected.day - offset + i);
              final isSelected = isSameDay(day, selected);
              final isToday = isSameDay(day, now);
              final indicator =
                  dayIndicator(context, day, byDay[day] ?? const [], now);
              final foreground = isSelected
                  ? Colors.white
                  : (isToday ? AppColors.accent : AppColors.ink);

              return Expanded(
                child: Semantics(
                  selected: isSelected,
                  button: true,
                  label: indicator.label,
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => onSelect(day),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color:
                            isSelected ? AppColors.accent : AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: isSelected
                                ? AppColors.accent
                                : isToday
                                    ? AppColors.accent
                                    : AppColors.border),
                      ),
                      child: Column(
                        children: [
                          Text(
                            localizations.narrowWeekdays[day.weekday % 7],
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isSelected
                                  ? Colors.white70
                                  : AppColors.inkFaint,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${day.day}',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(color: foreground),
                          ),
                          const SizedBox(height: 6),
                          _Dot(
                              key: ValueKey('dot-${day.toIso8601String()}'),
                              color: indicator.color == null
                                  ? null
                                  : isSelected
                                      ? Colors.white
                                      : indicator.color),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Full month: leading and trailing days from the neighbouring months keep the grid
/// rectangular; tapping one of them moves to that month.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid(
      {required this.selected, required this.byDay, required this.onSelect});

  final DateTime selected;
  final Map<DateTime, List<Task>> byDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final firstDay = localizations.firstDayOfWeekIndex;
    final lead = (DateTime(selected.year, selected.month, 1).weekday % 7 -
            firstDay +
            7) %
        7;
    final daysInMonth = DateTime(selected.year, selected.month + 1, 0).day;
    final rows = ((lead + daysInMonth) / 7).ceil();
    final now = DateTime.now();

    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Text(
                      localizations.narrowWeekdays[(firstDay + i) % 7],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: _MonthCell(
                      day: DateTime(
                          selected.year, selected.month, 1 - lead + r * 7 + c),
                      selected: selected,
                      now: now,
                      dayTasks: byDay[DateTime(selected.year, selected.month,
                              1 - lead + r * 7 + c)] ??
                          const [],
                      onSelect: onSelect,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.day,
    required this.selected,
    required this.now,
    required this.dayTasks,
    required this.onSelect,
  });

  final DateTime day;
  final DateTime selected;
  final DateTime now;
  final List<Task> dayTasks;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSelected = isSameDay(day, selected);
    final isToday = isSameDay(day, now);
    final inMonth = day.month == selected.month;
    final indicator = dayIndicator(context, day, dayTasks, now);
    final textColor = isSelected
        ? Colors.white
        : isToday
            ? AppColors.accent
            : inMonth
                ? AppColors.ink
                : AppColors.inkFaint;

    return Semantics(
      selected: isSelected,
      button: true,
      label: indicator.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onSelect(day),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          // A minimum, not a fixed height: rows grow with large text instead of clipping.
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(vertical: 6),
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.accent : null,
            borderRadius: BorderRadius.circular(8),
            border: isToday && !isSelected
                ? Border.all(color: AppColors.accent, width: 1.5)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  fontWeight:
                      isToday || isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              const SizedBox(height: 3),
              _Dot(
                  key: ValueKey('dot-${day.toIso8601String()}'),
                  color: indicator.color == null
                      ? null
                      : isSelected
                          ? Colors.white
                          : indicator.color!
                              .withValues(alpha: inMonth ? 1 : 0.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({super.key, required this.color});

  /// Null draws an invisible placeholder so rows keep their height.
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(
            color: color ?? Colors.transparent, shape: BoxShape.circle),
      );
}
