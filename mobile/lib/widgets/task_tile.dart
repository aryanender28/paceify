import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/network/api_client.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/date_labels.dart';
import '../core/utils/date_time_utils.dart';
import '../core/utils/feedback.dart';
import '../models/task.dart';
import '../providers/task_provider.dart';
import '../screens/task/task_detail_screen.dart';

Color priorityColor(TaskPriority priority) => switch (priority) {
      // Red stays reserved for overdue and errors, as in the Stitch screens.
      TaskPriority.high => AppColors.accent,
      TaskPriority.medium => AppColors.warning,
      TaskPriority.low => AppColors.outline,
    };

String priorityLabel(TaskPriority priority) =>
    '${priority.name[0].toUpperCase()}${priority.name.substring(1)}';

/// Local due time, or "Any time" when the user picked no time.
String dueTimeLabel(BuildContext context, Task task) =>
    task.dueDate != null && task.dueTime != null
        ? formatClock(context, task.dueDate!)
        : 'Any time';

/// Completes or reopens [task]; failures appear in a snackbar.
Future<void> toggleTaskCompletion(BuildContext context, Task task) async {
  final provider = context.read<TaskProvider>();
  try {
    await provider.setCompleted(task, !task.isCompleted);
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message);
  }
}

/// Rows separated by hairlines rather than cards.
List<Widget> taskTiles(List<Task> tasks, {bool showDate = false}) => [
      for (var i = 0; i < tasks.length; i++) ...[
        if (i > 0) const Divider(indent: 48),
        TaskTile(task: tasks[i], showDate: showDate),
      ],
    ];

class TaskTile extends StatelessWidget {
  const TaskTile({super.key, required this.task, this.showDate = false});

  final Task task;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = task.isCompleted;
    final overdue = task.isOverdue();
    final when = task.dueDate == null
        ? 'No date'
        : showDate
            ? '${relativeDayLabel(context, task.dueDate!)}, ${dueTimeLabel(context, task)}'
            : dueTimeLabel(context, task);
    final meta = [when, task.category].join(' · ');
    final muted = theme.textTheme.labelMedium;

    return InkWell(
      onTap: () => TaskDetailScreen.open(context, task.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              onPressed: () => toggleTaskCompletion(context, task),
              tooltip: done ? 'Reopen task' : 'Mark complete',
              icon: _Check(done: done),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: done ? AppColors.inkFaint : AppColors.ink,
                        decoration: done ? TextDecoration.lineThrough : null,
                        decorationColor: AppColors.inkFaint,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        if (overdue)
                          Text('Overdue',
                              style: muted?.copyWith(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w600)),
                        if (overdue) Text('·', style: muted),
                        Text(meta, style: muted),
                        Text('·', style: muted),
                        PriorityTag(priority: task.priority, dimmed: done),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12, left: 12),
              child: Text(formatMinutes(task.estimatedMinutes),
                  style: muted?.copyWith(
                      color: done ? AppColors.inkFaint : AppColors.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stitch round check: hollow when open, filled cobalt with a tick when done.
class _Check extends StatelessWidget {
  const _Check({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? AppColors.accent : AppColors.surface,
          border: Border.all(
              color: done ? AppColors.accent : AppColors.outline, width: 1.5),
        ),
        child: done
            ? const Icon(Icons.check, size: 14, color: Colors.white)
            : null,
      );
}

/// Dot plus word, so priority never relies on color alone.
class PriorityTag extends StatelessWidget {
  const PriorityTag({super.key, required this.priority, this.dimmed = false});

  final TaskPriority priority;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: dimmed ? AppColors.border : priorityColor(priority),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          priorityLabel(priority),
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(color: AppColors.inkMuted),
        ),
      ],
    );
  }
}
