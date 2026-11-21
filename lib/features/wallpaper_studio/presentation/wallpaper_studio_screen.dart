import 'package:flutter/material.dart';

import '../../../shared/widgets/coming_soon_view.dart';

class WallpaperStudioScreen extends StatelessWidget {
  const WallpaperStudioScreen({super.key});
  @override
  Widget build(BuildContext context) => const ComingSoonView(
    title: 'Wallpaper Studio',
    icon: Icons.wallpaper_rounded,
    milestone: 'M6',
  );
}
