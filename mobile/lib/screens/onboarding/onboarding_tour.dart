import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/brand.dart';

/// Real interface elements the tour points at.
enum TourTarget { progress, capacity, newTask, planner, activity, profile }

/// Hands the shell's target keys to its screens; outside the shell every lookup is null.
class TourTargets extends InheritedWidget {
  const TourTargets({super.key, required this.keys, required super.child});

  final Map<TourTarget, GlobalKey> keys;

  static GlobalKey? of(BuildContext context, TourTarget target) =>
      context.getInheritedWidgetOfExactType<TourTargets>()?.keys[target];

  @override
  bool updateShouldNotify(TourTargets oldWidget) => false;
}

/// Wraps [child] so the tour can find and highlight it.
class TourAnchor extends StatelessWidget {
  const TourAnchor({super.key, required this.target, required this.child});

  final TourTarget target;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: TourTargets.of(context, target), child: child);
}

typedef _Step = ({int tab, TourTarget? target, String title, String body});

const _steps = <_Step>[
  (
    tab: 0,
    target: null,
    title: 'Find your pace.',
    body:
        'Paceify helps you plan days you can actually finish: you compare the work you plan with the time you really have, and build a steady rhythm. Here is a one-minute look around.',
  ),
  (
    tab: 0,
    target: TourTarget.progress,
    title: 'Today',
    body:
        "Your day at a glance: how many of today's tasks are done, and below, every task due today. Tasks overdue from earlier days are listed first, so nothing slips.",
  ),
  (
    tab: 0,
    target: TourTarget.capacity,
    title: 'Daily capacity',
    body:
        'Planned is the time your tasks need; capacity is the time you have. Remaining is what is left. When you plan more than fits, Paceify tells you, so you can move something before the day overflows.',
  ),
  (
    tab: 0,
    target: TourTarget.newTask,
    title: 'Create tasks',
    body:
        'Add a task with a priority, a due date and optional time, an estimated duration and a category. The duration is what fills your daily capacity.',
  ),
  (
    tab: 1,
    target: TourTarget.planner,
    title: 'Planner',
    body:
        'Switch between Week and Month, tap any date to see its tasks, and use search and filters to find anything. A dot marks days that have tasks.',
  ),
  (
    tab: 2,
    target: TourTarget.activity,
    title: 'Activity',
    body:
        'Review your progress: tasks completed and pending, your completion rate, the last seven days and the time you have invested.',
  ),
  (
    tab: 3,
    target: TourTarget.profile,
    title: 'Profile',
    body:
        'Set your daily availability, the capacity Today measures your plan against, and manage your name, email and password. You can replay this tour from here any time.',
  ),
];

/// Step-by-step walkthrough over the live app: dims everything except the element it
/// explains. Shown after registering and when replayed from Profile.
class OnboardingTour extends StatefulWidget {
  const OnboardingTour(
      {super.key, required this.onShowTab, required this.onDone});

  /// Switches the shell to the tab a step talks about.
  final ValueChanged<int> onShowTab;

  /// Finished or skipped.
  final VoidCallback onDone;

  @override
  State<OnboardingTour> createState() => _OnboardingTourState();
}

class _OnboardingTourState extends State<OnboardingTour> {
  int _step = 0;
  Rect? _hole;

  _Step get _current => _steps[_step];
  bool get _last => _step == _steps.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(0));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.sizeOf(
        context); // re-measure after rotation or a keyboard change
    _measureAfterFrame();
  }

  Future<void> _show(int step) async {
    if (!mounted) return;
    setState(() => _step = step);
    widget.onShowTab(_current.tab);
    // Let the tab switch build, then bring the target on screen and measure it.
    await WidgetsBinding.instance.endOfFrame;
    final targetContext = _keyFor(_current.target)?.currentContext;
    if (targetContext != null && targetContext.mounted) {
      await Scrollable.ensureVisible(targetContext,
          alignment: 0.2, duration: _motion(const Duration(milliseconds: 250)));
    }
    _measureAfterFrame();
  }

  void _finish() {
    widget.onShowTab(0);
    widget.onDone();
  }

  Duration _motion(Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

  GlobalKey? _keyFor(TourTarget? target) =>
      target == null ? null : TourTargets.of(context, target);

  void _measureAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final rect = _measure();
      if (rect != _hole) setState(() => _hole = rect);
    });
  }

  /// The target's rectangle in this overlay's coordinates, or null when there is none.
  Rect? _measure() {
    final target = _keyFor(_current.target)?.currentContext?.findRenderObject();
    final overlay = context.findRenderObject();
    if (target is! RenderBox ||
        !target.attached ||
        !target.hasSize ||
        overlay is! RenderBox) {
      return null;
    }
    final topLeft = overlay.globalToLocal(target.localToGlobal(Offset.zero));
    final rect = (topLeft & target.size).inflate(6);
    // Keep the cut-out inside the screen even for tall targets.
    return rect.intersect(Offset.zero & overlay.size);
  }

  @override
  Widget build(BuildContext context) {
    final duration = _motion(const Duration(milliseconds: 300));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _step > 0 ? _show(_step - 1) : _finish();
      },
      child: BlockSemantics(
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: 'Paceify tour',
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final hole = _current.target == null ? null : _hole;
              return Stack(
                children: [
                  // Swallows taps so the app underneath can't be used mid-tour.
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {},
                      child: TweenAnimationBuilder<Rect?>(
                        // No target: an empty window in the middle, so the next
                        // highlight grows out of it.
                        tween: RectTween(
                            end: hole ??
                                Rect.fromCenter(
                                    center: size.center(Offset.zero),
                                    width: 0,
                                    height: 0)),
                        duration: duration,
                        curve: const Cubic(0.2, 0, 0, 1),
                        builder: (context, rect, _) =>
                            CustomPaint(painter: _ScrimPainter(rect)),
                      ),
                    ),
                  ),
                  _positionedCard(size, hole, duration),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _positionedCard(Size size, Rect? hole, Duration duration) {
    final card = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: _card(),
    );
    final padding = MediaQuery.paddingOf(context);
    if (hole == null) {
      return Positioned.fill(
        child: SafeArea(
          child: Center(
              child: Padding(padding: const EdgeInsets.all(16), child: card)),
        ),
      );
    }
    // Card on whichever side of the highlight has more room.
    final below = hole.center.dy < size.height / 2;
    final room = below
        ? size.height - hole.bottom - 12 - padding.bottom - 8
        : hole.top - 12 - padding.top - 8;
    // A highlight that fills the screen (e.g. an empty page) leaves no room
    // beside it: lay the card over its lower part instead of squeezing it away.
    final over = room < 280;
    return AnimatedPositioned(
      duration: duration,
      curve: const Cubic(0.2, 0, 0, 1),
      left: 16,
      right: 16,
      top: below && !over ? hole.bottom + 12 : null,
      bottom: over
          ? size.height - hole.bottom + 16
          : below
              ? null
              : size.height - hole.top + 12,
      child: Align(
        alignment:
            below && !over ? Alignment.topCenter : Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: over ? hole.bottom - 16 - padding.top - 8 : room),
          child: SingleChildScrollView(child: card),
        ),
      ),
    );
  }

  Widget _card() {
    final theme = Theme.of(context);
    final step = _current;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
        child: AnimatedSwitcher(
          duration: _motion(const Duration(milliseconds: 220)),
          child: Column(
            key: ValueKey(_step),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('${_step + 1} of ${_steps.length}',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: AppColors.accent)),
                  const SizedBox(width: 12),
                  Expanded(child: _Cadence(step: _step, total: _steps.length)),
                  if (!_last)
                    TextButton(
                      onPressed: _finish,
                      child: const Text('Skip'),
                    )
                  else
                    const SizedBox(height: 48),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (step.target == null) ...[
                      const PaceifyMark(size: 32),
                      const SizedBox(height: 12),
                    ],
                    Semantics(
                      header: true,
                      child: Text(step.title,
                          style: step.target == null
                              ? theme.textTheme.displaySmall
                              : theme.textTheme.titleLarge),
                    ),
                    const SizedBox(height: 8),
                    Text(step.body, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        if (_step > 0) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _show(_step - 1),
                              child: const Text('Back'),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: FilledButton(
                            onPressed: _last ? _finish : () => _show(_step + 1),
                            child: Text(_last
                                ? 'Finish'
                                : _step == 0
                                    ? 'Show me around'
                                    : 'Next'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Progress as short bars, echoing the Stitch "cadence rule".
class _Cadence extends StatelessWidget {
  const _Cadence({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < total; i++)
              Flexible(
                child: Container(
                  height: 3,
                  margin: const EdgeInsets.only(right: 4),
                  constraints: const BoxConstraints(maxWidth: 18),
                  decoration: BoxDecoration(
                    color: i <= step ? AppColors.accent : AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Dims the screen, leaving a rounded window (with an accent outline) over [hole].
class _ScrimPainter extends CustomPainter {
  const _ScrimPainter(this.hole);

  final Rect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final scrim = Path()..addRect(Offset.zero & size);
    final paint = Paint()..color = AppColors.ink.withValues(alpha: 0.62);
    if (hole == null || hole!.width < 1 || hole!.height < 1) {
      canvas.drawPath(scrim, paint);
      return;
    }
    final window = RRect.fromRectAndRadius(hole!, const Radius.circular(12));
    canvas.drawPath(
        Path.combine(PathOperation.difference, scrim, Path()..addRRect(window)),
        paint);
    canvas.drawRRect(
        window,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.cobaltSoft);
  }

  @override
  bool shouldRepaint(_ScrimPainter old) => old.hole != hole;
}
