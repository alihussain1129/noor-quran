import 'package:flutter/material.dart';

import '../../app/design_system/noor_tokens.dart';
import '../../app/theme/noor_reader_palette.dart';

/// The one gold-bordered surface used on decorative screens.
class NoorPanel extends StatelessWidget {
  const NoorPanel({
    super.key,
    required this.palette,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(NoorSpacing.md),
  });
  final NoorReaderPalette palette;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: palette.accent.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
