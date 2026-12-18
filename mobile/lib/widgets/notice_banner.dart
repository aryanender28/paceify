import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Inline message in a tinted box (Stitch login feedback row). Announced to screen readers.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner(this.message, {super.key, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.danger : AppColors.accent;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isError ? AppColors.dangerSoft : AppColors.accentSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(message,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: color, fontWeight: FontWeight.w500)),
      ),
    );
  }
}
