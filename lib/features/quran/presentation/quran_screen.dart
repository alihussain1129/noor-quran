import 'package:flutter/material.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/coming_soon_view.dart';

class QuranScreen extends StatelessWidget {
  const QuranScreen({super.key});
  @override
  Widget build(BuildContext context) => ComingSoonView(
    title: AppLocalizations.of(context).tabQuran,
    icon: Icons.menu_book_rounded,
    milestone: 'M3',
  );
}
