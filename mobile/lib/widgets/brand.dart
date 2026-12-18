import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The Paceify cadence mark, drawn from the Stitch SVG (viewBox 0 0 22 22):
/// three rising bars and a dot.
class PaceifyMark extends StatelessWidget {
  const PaceifyMark({super.key, this.size = 22, this.color = AppColors.cobalt});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
            size: Size.square(size), painter: _CadencePainter(color)),
      );
}

class _CadencePainter extends CustomPainter {
  const _CadencePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 22, size.height / 22);
    Paint fill(double opacity) =>
        Paint()..color = color.withValues(alpha: opacity);
    RRect bar(double x, double y, double h) => RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, 3, h), const Radius.circular(1.5));

    canvas.drawRRect(bar(2, 13, 6), fill(0.45));
    canvas.drawRRect(bar(7, 8, 11), fill(0.75));
    canvas.drawRRect(bar(12, 3, 16), fill(1));
    canvas.drawCircle(const Offset(18.5, 11), 1.5, fill(0.6));
  }

  @override
  bool shouldRepaint(_CadencePainter old) => old.color != color;
}

/// Mark plus wordmark, as in the Stitch login and screen headers.
class PaceifyWordmark extends StatelessWidget {
  const PaceifyWordmark({super.key, this.showTagline = false});

  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Paceify',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const PaceifyMark(),
          const SizedBox(width: 8),
          Flexible(
            flex: 0,
            child: Text('Paceify',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: theme.textTheme.titleMedium),
          ),
          if (showTagline) ...[
            const SizedBox(width: 8),
            const Text('/', style: TextStyle(color: AppColors.border)),
            const SizedBox(width: 8),
            Flexible(
              child: Text('Find your pace.',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall),
            ),
          ],
        ],
      ),
    );
  }
}

/// Top bar of the four main tabs: brand on the left, an optional action on the right,
/// a hairline underneath.
class BrandHeader extends StatelessWidget implements PreferredSizeWidget {
  const BrandHeader({super.key, this.onNewTask, this.newTaskKey});

  final VoidCallback? onNewTask;
  final Key? newTaskKey;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: preferredSize.height,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: LayoutBuilder(builder: (context, constraints) {
            // Small phones or large text: drop the tagline and shrink the button to its icon.
            final narrow = constraints.maxWidth <
                MediaQuery.textScalerOf(context).scale(330);
            return Row(
              children: [
                Expanded(child: PaceifyWordmark(showTagline: !narrow)),
                if (onNewTask != null) ...[
                  const SizedBox(width: 12),
                  if (narrow)
                    IconButton.outlined(
                      key: newTaskKey,
                      tooltip: 'New task',
                      onPressed: onNewTask,
                      color: AppColors.accent,
                      style: IconButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        backgroundColor: AppColors.surface,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.add),
                    )
                  else
                    OutlinedButton.icon(
                      key: newTaskKey,
                      onPressed: onNewTask,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('New task'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        foregroundColor: AppColors.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                ],
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// Thin determinate bar (Stitch progress strip), 4px with rounded ends.
class PaceBar extends StatelessWidget {
  const PaceBar(
      {super.key,
      required this.value,
      this.color = AppColors.cobalt,
      this.height = 4,
      this.semanticsLabel});

  final double value;
  final Color color;
  final double height;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: height,
        color: color,
        backgroundColor: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(height),
        semanticsLabel: semanticsLabel,
      );
}
