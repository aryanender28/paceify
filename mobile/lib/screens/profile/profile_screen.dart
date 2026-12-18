import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/feedback.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/brand.dart';
import '../../widgets/form_sheet.dart';
import '../../widgets/section_label.dart';
import '../onboarding/onboarding_tour.dart';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _openSheet(
      BuildContext context, Widget sheet, String savedMessage) async {
    final saved = await FormSheet.show(context, sheet);
    if (saved && context.mounted) showSnack(context, savedMessage);
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again on this device.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Log out')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final initials = user.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return Scaffold(
      appBar: const BrandHeader(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.accentSoft,
                child: Text(initials,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: AppColors.accent)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child:
                          Text(user.name, style: theme.textTheme.headlineSmall),
                    ),
                    const SizedBox(height: 2),
                    Text(user.email, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => _openSheet(
                    context, const _AccountSheet(), 'Profile updated'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14)),
                child: const Text('Edit'),
              ),
            ],
          ),
          TourAnchor(
            target: TourTarget.profile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionLabel('Daily availability', top: 32),
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Available hours per day'),
                  subtitle: Text(formatMinutes(user.dailyCapacityMinutes)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openSheet(context, const _CapacitySheet(),
                      'Daily availability updated'),
                ),
                Text(
                  'Paceify compares this with the work you plan for each day, on Today and in the Planner.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SectionLabel('Account', top: 32),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Name and email'),
            subtitle: Text('${user.name} · ${user.email}',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                _openSheet(context, const _AccountSheet(), 'Profile updated'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Password'),
            subtitle: const Text('Change your password'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                _openSheet(context, const _PasswordSheet(), 'Password changed'),
          ),
          const SectionLabel('Help', top: 32),
          ListTile(
            leading: const Icon(Icons.explore_outlined),
            title: const Text('Replay tutorial'),
            subtitle: const Text(
                'A one-minute tour of Today, Planner, Activity and Profile'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.read<AuthProvider>().replayTour(),
          ),
          const SizedBox(height: 40),
          OutlinedButton.icon(
            onPressed: () => _confirmLogout(context),
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
    );
  }
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet();

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late final TextEditingController _name;
  late final TextEditingController _email;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _name = TextEditingController(text: user?.name ?? '');
    _email = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormSheet(
      title: 'Name and email',
      onSubmit: () => context
          .read<AuthProvider>()
          .updateProfile(name: _name.text.trim(), email: _email.text.trim()),
      children: [
        AppTextField(
          controller: _name,
          label: 'Name',
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          validator: (v) {
            final text = v?.trim() ?? '';
            if (text.isEmpty) return 'Enter your name';
            if (text.length > 80) return 'Keep your name under 80 characters';
            return null;
          },
        ),
        AppTextField(
          controller: _email,
          label: 'Email',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '')
              ? null
              : 'Enter a valid email',
        ),
      ],
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet();

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormSheet(
      title: 'Change password',
      submitLabel: 'Change password',
      onSubmit: () => context
          .read<AuthProvider>()
          .changePassword(_current.text, _next.text),
      children: [
        AppTextField(
          controller: _current,
          label: 'Current password',
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          validator: (v) =>
              (v == null || v.isEmpty) ? 'Enter your current password' : null,
        ),
        AppTextField(
          controller: _next,
          label: 'New password',
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          validator: (v) {
            if (v == null || v.length < 8) return 'Use at least 8 characters';
            if (v.length > 72) return 'Use at most 72 characters';
            if (v == _current.text) {
              return 'Choose a password different from the current one';
            }
            return null;
          },
        ),
        AppTextField(
          controller: _confirm,
          label: 'Confirm new password',
          obscureText: true,
          textInputAction: TextInputAction.done,
          validator: (v) => v == _next.text ? null : 'Passwords do not match',
        ),
      ],
    );
  }
}

class _CapacitySheet extends StatefulWidget {
  const _CapacitySheet();

  @override
  State<_CapacitySheet> createState() => _CapacitySheetState();
}

class _CapacitySheetState extends State<_CapacitySheet> {
  static const _min = 30;
  static const _max = 16 * 60;
  late int _minutes;

  @override
  void initState() {
    super.initState();
    final current =
        context.read<AuthProvider>().user?.dailyCapacityMinutes ?? 480;
    // Snap to the slider's 30-minute steps.
    _minutes = ((current / 30).round() * 30).clamp(_min, _max);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormSheet(
      title: 'Available hours per day',
      onSubmit: () => context
          .read<AuthProvider>()
          .updateProfile(dailyCapacityMinutes: _minutes),
      children: [
        Text(
          'How much focused work can you realistically do on a typical day?',
          style: theme.textTheme.bodyMedium,
        ),
        Center(
            child: Text(formatMinutes(_minutes),
                style: theme.textTheme.displaySmall)),
        Slider(
          value: _minutes.toDouble(),
          min: _min.toDouble(),
          max: _max.toDouble(),
          divisions: (_max - _min) ~/ 30,
          label: formatMinutes(_minutes),
          semanticFormatterCallback: (v) => formatMinutes(v.round()),
          onChanged: (v) => setState(() => _minutes = v.round()),
        ),
      ],
    );
  }
}
