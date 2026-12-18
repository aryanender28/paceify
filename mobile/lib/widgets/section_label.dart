import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Stitch group heading: sentence-case title with a hairline underneath and an optional
/// figure on the right. Separates sections without boxing them in.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text,
      {super.key, this.trailing, this.top = 28, this.color});

  final String text;
  final Widget? trailing;
  final double top;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 4),
      child: DecoratedBox(
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(text,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(color: color)),
                ),
              ),
              // Shares the row so long trailing text wraps on narrow screens instead of overflowing.
              if (trailing != null) ...[
                const SizedBox(width: 12),
                Expanded(
                  child:
                      Align(alignment: Alignment.centerRight, child: trailing!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
