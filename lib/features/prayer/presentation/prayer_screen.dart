import 'package:flutter/material.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/coming_soon_view.dart';

class PrayerScreen extends StatelessWidget {
  const PrayerScreen({super.key});
  @override
  Widget build(BuildContext context) => ComingSoonView(
    title: AppLocalizations.of(context).tabPrayer,
    icon: Icons.access_time_rounded,
    milestone: 'M4',
  );
}
