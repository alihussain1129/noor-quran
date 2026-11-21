import 'package:flutter/material.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/coming_soon_view.dart';

class WallpaperStudioScreen extends StatelessWidget {
  const WallpaperStudioScreen({super.key});
  @override
  Widget build(BuildContext context) => ComingSoonView(
    title: AppLocalizations.of(context).wallpaperStudio,
    icon: Icons.wallpaper_rounded,
    milestone: 'M6',
  );
}
