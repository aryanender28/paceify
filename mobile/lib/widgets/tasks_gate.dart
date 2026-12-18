import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils/feedback.dart';
import '../models/task.dart';
import '../providers/task_provider.dart';
import 'empty_state.dart';

/// Shows a spinner or an error until the user's tasks first load, then [builder].
class TasksGate extends StatelessWidget {
  const TasksGate({super.key, required this.builder});

  final Widget Function(BuildContext context, List<Task> tasks) builder;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    if (provider.hasLoaded) return builder(context, provider.tasks);
    if (provider.error != null && !provider.isLoading) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your tasks",
        message: provider.error!,
        action: OutlinedButton(
            onPressed: provider.load, child: const Text('Try again')),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

/// Pull-to-refresh handler: reloads tasks and reports a failure without dropping what is shown.
Future<void> refreshTasks(BuildContext context) async {
  final provider = context.read<TaskProvider>();
  await provider.load();
  if (provider.error != null && context.mounted) {
    showSnack(context, provider.error!);
  }
}
