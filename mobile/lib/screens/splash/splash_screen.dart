import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/brand.dart';

/// Shown only while the saved session is being checked: no artificial delay.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // Runs once (never repeats), so it cannot hold the app on this screen.
  late final _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  late final _entrance = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.3, curve: Cubic(0.2, 0, 0, 1)));
  late final _fill = Tween<double>(begin: 0.15, end: 0.72).animate(
      CurvedAnimation(parent: _controller, curve: const Cubic(0.2, 0, 0, 1)));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        // Center: a Column is only as wide as its widest child, so it would hug the left edge.
        child: Center(
          child: Column(
            children: [
              const Spacer(),
              FadeTransition(
                opacity: _entrance,
                child: SlideTransition(
                  position:
                      Tween(begin: const Offset(0, 0.06), end: Offset.zero)
                          .animate(_entrance),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius:
                              BorderRadius.circular(AppTheme.sheetRadius),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const PaceifyMark(size: 32),
                      ),
                      const SizedBox(height: 16),
                      Text('Paceify', style: theme.textTheme.displaySmall),
                      const SizedBox(height: 4),
                      Text('Find your pace.',
                          style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 112,
                child: AnimatedBuilder(
                  animation: _fill,
                  builder: (context, _) => PaceBar(
                      value: _fill.value, semanticsLabel: 'Loading Paceify'),
                ),
              ),
              const SizedBox(height: 12),
              Text('Preparing your day', style: theme.textTheme.labelSmall),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
