import 'package:flutter/material.dart';

import '../../../shared/widgets/coming_soon_view.dart';

class PrayerScreen extends StatelessWidget {
  const PrayerScreen({super.key});
  @override
  Widget build(BuildContext context) => const ComingSoonView(
    title: 'Prayer',
    icon: Icons.access_time_rounded,
    milestone: 'M4',
  );
}
