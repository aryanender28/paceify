import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/feedback.dart';
import '../../models/task.dart';
import '../../providers/task_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/task_tile.dart';
import 'task_form_screen.dart';

class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  static Future<void> open(BuildContext context, String taskId) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
            builder: (_) => TaskDetailScreen(taskId: taskId)),
      );

  Future<void> _confirmDelete(BuildContext context, Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text(
            '"${task.title}" will be permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final provider = context.read<TaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await provider.delete(task.id);
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Task deleted')));
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = context.watch<TaskProvider>().byId(taskId);
    if (task == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.search_off,
          title: 'Task not found',
          message: 'It may have been deleted.',
        ),
      );
    }

    final theme = Theme.of(context);
    final overdue = task.isOverdue();
    final (statusText, statusColor, statusTint, statusIcon) = task.isCompleted
        ? (
            'Completed',
            AppColors.success,
            AppColors.successSoft,
            Icons.check_circle_outline
          )
        : overdue
            ? (
                'Overdue',
                AppColors.danger,
                AppColors.dangerSoft,
                Icons.error_outline
              )
            : (
                'Pending',
                AppColors.accent,
                AppColors.accentSoft,
                Icons.radio_button_unchecked
              );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task details'),
        shape: const Border(bottom: BorderSide(color: AppColors.border)),
        actions: [
          IconButton(
            tooltip: 'Edit task',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => TaskFormScreen.open(context, task: task),
          ),
          IconButton(
            tooltip: 'Delete task',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context, task),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Pill(
                  icon: statusIcon,
                  text: statusText,
                  color: statusColor,
                  background: statusTint),
              _Pill(
                  text: '${priorityLabel(task.priority)} priority',
                  color: AppColors.inkMuted,
                  background: AppColors.surfaceMuted,
                  dot: priorityColor(task.priority)),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(task.title, style: theme.textTheme.headlineMedium),
          ),
          if (task.description.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(task.description,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: AppColors.inkMuted, height: 1.5)),
          ],
          const SizedBox(height: 28),
          const Divider(),
          _DetailRow(
              icon: Icons.flag_outlined,
              label: 'Priority',
              child: PriorityTag(priority: task.priority)),
          _DetailRow(
            icon: Icons.calendar_today_outlined,
            label: 'Due date',
            value: task.dueDate == null
                ? 'No date'
                : MaterialLocalizations.of(context)
                    .formatFullDate(task.dueDate!),
          ),
          _DetailRow(
              icon: Icons.schedule,
              label: 'Due time',
              value: dueTimeLabel(context, task)),
          _DetailRow(
              icon: Icons.hourglass_top,
              label: 'Estimated duration',
              value: formatMinutes(task.estimatedMinutes)),
          _DetailRow(
              icon: Icons.label_outline,
              label: 'Category',
              value: task.category),
          if (task.completedAt != null)
            _DetailRow(
              icon: Icons.check_circle_outline,
              label: 'Completed',
              value:
                  '${relativeDayLabel(context, task.completedAt!)}, ${formatClock(context, task.completedAt!)}',
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: task.isCompleted
              ? OutlinedButton.icon(
                  onPressed: () => toggleTaskCompletion(context, task),
                  icon: const Icon(Icons.replay),
                  label: const Text('Reopen task'),
                )
              : PrimaryButton(
                  label: 'Mark complete',
                  onPressed: () => toggleTaskCompletion(context, task)),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(
      {required this.icon, required this.label, this.value, this.child});

  final IconData icon;
  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              // Short fixed labels keep their width; long values wrap, right-aligned.
              Icon(icon, size: 18, color: AppColors.inkMuted),
              const SizedBox(width: 12),
              Text(label, style: theme.textTheme.bodyMedium),
              const SizedBox(width: 16),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: child ??
                      Text(value ?? '',
                          textAlign: TextAlign.end,
                          style: theme.textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w500)),
                ),
              ),
            ],
          ),
        ),
        const Divider(),
      ],
    );
  }
}

/// Small tinted label, as in the Stitch task details header.
class _Pill extends StatelessWidget {
  const _Pill(
      {required this.text,
      required this.color,
      required this.background,
      this.icon,
      this.dot});

  final String text;
  final Color color;
  final Color background;
  final IconData? icon;
  final Color? dot;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(4)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
            ],
            if (dot != null) ...[
              Container(
                  width: 6,
                  height: 6,
                  decoration:
                      BoxDecoration(color: dot, shape: BoxShape.circle)),
              const SizedBox(width: 6),
            ],
            Text(text,
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
