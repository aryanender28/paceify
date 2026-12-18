import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/task.dart';
import '../../providers/task_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/brand.dart';
import '../../widgets/notice_banner.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_label.dart';
import '../../widgets/task_tile.dart';

const _defaultCategories = ['General', 'Work', 'Personal', 'Health', 'Study'];
const _durationPresets = [15, 30, 45, 60, 90, 120];

/// Creates a task, or edits [task] when given.
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.task, this.initialDate});

  final Task? task;
  final DateTime? initialDate;

  static Future<Task?> open(BuildContext context,
          {Task? task, DateTime? initialDate}) =>
      Navigator.of(context).push<Task>(
        MaterialPageRoute(
            builder: (_) =>
                TaskFormScreen(task: task, initialDate: initialDate)),
      );

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _minutes;
  late final TextEditingController _category;
  late TaskPriority _priority;
  DateTime? _day;
  TimeOfDay? _time;
  bool _saving = false;
  String? _error;
  String? _dateError;
  late final String _initialSnapshot;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _title = TextEditingController(text: task?.title ?? '');
    _description = TextEditingController(text: task?.description ?? '');
    _minutes = TextEditingController(text: '${task?.estimatedMinutes ?? 30}');
    _category = TextEditingController(text: task?.category ?? 'General');
    _priority = task?.priority ?? TaskPriority.medium;
    if (task == null) {
      _day = dateOnly(widget.initialDate ?? DateTime.now());
    } else if (task.dueDate != null) {
      _day = dateOnly(task.dueDate!);
      if (task.dueTime != null) _time = TimeOfDay.fromDateTime(task.dueDate!);
    }
    _initialSnapshot = _snapshot();
  }

  /// Everything the user can change, to detect unsaved edits.
  String _snapshot() => [
        _title.text,
        _description.text,
        _minutes.text,
        _category.text,
        _priority.name,
        _day?.toIso8601String(),
        _time?.hour,
        _time?.minute,
      ].join('|');

  Future<void> _leave() async {
    if (_snapshot() != _initialSnapshot) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your changes to this task have not been saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _minutes.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      setState(() {
        _day = picked;
        _dateError = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
        context: context,
        initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0));
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    if (_day == null) setState(() => _dateError = 'Pick a due date');
    if (!valid || _day == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    final time = _time == null
        ? null
        : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}';
    final payload = Task(
      id: widget.task?.id ?? '',
      title: _title.text.trim(),
      description: _description.text.trim(),
      priority: _priority,
      dueDate: combineDueDate(_day!, time),
      dueTime: time,
      estimatedMinutes: int.parse(_minutes.text.trim()),
      category: _category.text.trim(),
    ).toJson();

    final provider = context.read<TaskProvider>();
    try {
      final saved = _isEditing
          ? await provider.update(widget.task!.id, payload)
          : await provider.create(payload);
      if (mounted) Navigator.of(context).pop(saved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.details);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String>{
      ..._defaultCategories,
      for (final t in context.watch<TaskProvider>().tasks) t.category,
    }.toList();
    final today = dateOnly(DateTime.now());
    final tomorrow = DateTime(today.year, today.month, today.day + 1);

    // Back (button, gesture or app bar) asks before dropping edits; saving pops directly.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit task' : 'New task'),
          shape: const Border(bottom: BorderSide(color: AppColors.border)),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 20),
              child: Center(child: PaceifyWordmark()),
            ),
          ],
        ),
        // Stitch action bar: Cancel and Save stay reachable at the bottom.
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : _leave,
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: PrimaryButton(
                        label: _isEditing ? 'Save changes' : 'Create task',
                        loading: _saving,
                        onPressed: _save),
                  ),
                ],
              ),
            ),
          ),
        ),
        body: Form(
          key: _formKey,
          // Not a lazy ListView: Form.validate() only checks fields that are currently built.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _title,
                  label: 'Task title',
                  hint: 'e.g. Draft the weekly report',
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return 'Enter a title';
                    if (text.length > 200) {
                      return 'Keep the title under 200 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _description,
                  label: 'Description',
                  hint: 'Optional: context, steps or notes',
                  minLines: 3,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.newline,
                  keyboardType: TextInputType.multiline,
                  validator: (v) => (v?.trim().length ?? 0) > 2000
                      ? 'Keep the description under 2000 characters'
                      : null,
                ),
                const SectionLabel('Priority', top: 28),
                const SizedBox(height: 8),
                SegmentedButton<TaskPriority>(
                  showSelectedIcon: false,
                  segments: [
                    for (final p in TaskPriority.values)
                      ButtonSegment(
                        value: p,
                        label: Text(priorityLabel(p)),
                        icon: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                              color: priorityColor(p), shape: BoxShape.circle),
                        ),
                      ),
                  ],
                  selected: {_priority},
                  onSelectionChanged: (s) =>
                      setState(() => _priority = s.first),
                ),
                SectionLabel(
                  'Schedule',
                  top: 28,
                  trailing: Wrap(
                    spacing: 8,
                    children: [
                      for (final (label, day) in [
                        ('Today', today),
                        ('Tomorrow', tomorrow)
                      ])
                        ChoiceChip(
                          label: Text(label),
                          visualDensity: VisualDensity.compact,
                          selected: _day != null && isSameDay(_day!, day),
                          onSelected: (_) => setState(() {
                            _day = day;
                            _dateError = null;
                          }),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _PickerField(
                  label: 'Due date',
                  icon: Icons.calendar_today_outlined,
                  value: _day == null
                      ? 'Pick a date'
                      : MaterialLocalizations.of(context).formatFullDate(_day!),
                  errorText: _dateError,
                  onTap: _pickDate,
                ),
                const SizedBox(height: 16),
                _PickerField(
                  label: 'Due time',
                  icon: Icons.schedule,
                  value: _time == null
                      ? 'Any time that day'
                      : formatClock(context,
                          DateTime(2000, 1, 1, _time!.hour, _time!.minute)),
                  onTap: _pickTime,
                  onClear:
                      _time == null ? null : () => setState(() => _time = null),
                ),
                const SectionLabel('Estimated duration', top: 28),
                const SizedBox(height: 8),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _minutes,
                  builder: (context, value, _) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in _durationPresets)
                        ChoiceChip(
                          label: Text(formatMinutes(preset)),
                          selected: value.text.trim() == '$preset',
                          onSelected: (_) => _minutes.text = '$preset',
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _minutes,
                  label: 'Minutes',
                  hint: 'Or type any length, 1 to 1440',
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final minutes = int.tryParse(v?.trim() ?? '');
                    if (minutes == null) {
                      return 'Enter the duration in whole minutes';
                    }
                    if (minutes < 1 || minutes > 1440) {
                      return 'Use between 1 and 1440 minutes';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                // One "Category" label: the field's own. Suggestions sit right under it.
                AppTextField(
                  controller: _category,
                  label: 'Category',
                  hint: 'Pick one below or type your own',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return 'Enter a category';
                    if (text.length > 50) {
                      return 'Keep the category under 50 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _category,
                  builder: (context, value, _) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in categories)
                        ChoiceChip(
                          label: Text(c),
                          selected: value.text.trim().toLowerCase() ==
                              c.toLowerCase(),
                          onSelected: (_) => _category.text = c,
                        ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 20),
                  NoticeBanner(_error!, isError: true),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Label above a field-like box that opens a picker (matches [AppTextField]).
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.icon,
    required this.value,
    required this.onTap,
    this.onClear,
    this.errorText,
  });

  final String label;
  final IconData icon;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(label,
              style:
                  theme.textTheme.labelMedium?.copyWith(color: AppColors.ink)),
        ),
        const SizedBox(height: 6),
        Semantics(
          button: true,
          label: label,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: InputDecorator(
              decoration: InputDecoration(
                prefixIcon: Icon(icon, size: 20),
                errorText: errorText,
                suffixIcon: onClear == null
                    ? null
                    : IconButton(
                        tooltip: 'Clear $label',
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: onClear),
              ),
              child: Text(value, style: theme.textTheme.bodyLarge),
            ),
          ),
        ),
      ],
    );
  }
}
