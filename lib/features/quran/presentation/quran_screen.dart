import 'package:flutter/material.dart';

import '../../../shared/widgets/coming_soon_view.dart';

class QuranScreen extends StatelessWidget {
  const QuranScreen({super.key});
  @override
  Widget build(BuildContext context) => const ComingSoonView(
    title: 'Quran',
    icon: Icons.menu_book_rounded,
    milestone: 'M3',
  );
}
