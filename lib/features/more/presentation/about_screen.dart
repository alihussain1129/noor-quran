import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';
import '../../../core/localization/generated/app_localizations.dart';

/// Contact address shown in About. Leave empty to hide the row.
const kContactEmail = 'alihussainkhushimuhammad@gmail.com';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  Widget _section(
    BuildContext context,
    String title,
    String body,
    IconData icon,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: cs.primary),
            const SizedBox(width: NoorSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(body, style: const TextStyle(height: 1.55)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    const version = 'Version 1.0.0 (build 1)';
    return Scaffold(
      appBar: AppBar(title: Text(l.aboutTitle)),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.lg),
        children: [
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                gradient: NoorColors.heroGradient,
                borderRadius: BorderRadius.circular(28),
                boxShadow: NoorShadows.glow(),
              ),
              alignment: Alignment.center,
              child: const Text(
                'نور',
                style: TextStyle(
                  color: NoorColors.gold,
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.lg),
          Center(
            child: Text(
              l.tagline,
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(version, style: TextStyle(color: cs.onSurfaceVariant)),
          ),
          const SizedBox(height: NoorSpacing.lg),
          _section(
            context,
            'About Noor',
            'Noor is intended to bring Quran reading, translations, Hadith, Tafseer, duas, prayer tools, and daily reminders together in one place. May it be a means of benefit, learning, and remembrance.',
            Icons.light_mode_outlined,
          ),
          _section(
            context,
            'Our approach',
            'We aim to keep the experience calm, accessible, and useful. Content availability varies by installed pack; the app does not claim that every collection or edition is included.',
            Icons.volunteer_activism_outlined,
          ),
          _section(
            context,
            'Offline use',
            'Many readers and tools are designed for offline use. Some resources depend on content packs being installed first. Please check the Sources and content screens for availability and source information.',
            Icons.offline_bolt_outlined,
          ),
          _section(
            context,
            'Privacy',
            'Noor is designed around local use and offline access. Location-dependent prayer features may use your location when you enable them. Review Android permissions and feature settings to control access.',
            Icons.privacy_tip_outlined,
          ),
          _section(
            context,
            'Developed by Ali Hussain',
            'Built with the hope of making beneficial Islamic resources and everyday worship tools easier to access. This is a humble personal effort, not a claim of scholarly authority.',
            Icons.person_outline_rounded,
          ),
          _section(
            context,
            'Software development services',
            'Independent software development, custom coding, application development, and practical software solutions for business workflows.',
            Icons.code_rounded,
          ),
          _section(
            context,
            'Businesses served',
            'Software services provided to Exalted Coding, Packaging Alkiswa Impex, and FICELLE ATELIER. These are professional service credits and do not imply ownership, sponsorship, or endorsement of Noor.',
            Icons.business_outlined,
          ),
          if (kContactEmail.isNotEmpty)
            Card(
              child: ListTile(
                leading: Icon(Icons.mail_outline_rounded, color: cs.primary),
                title: const Text(
                  'Contact',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const SelectableText(kContactEmail),
                trailing: IconButton(
                  tooltip: 'Copy email',
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () async {
                    await Clipboard.setData(
                      const ClipboardData(text: kContactEmail),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Email copied')),
                    );
                  },
                ),
              ),
            ),
          _section(
            context,
            'Acknowledgements and sources',
            'Quran text, translations, and other Islamic resources belong to their respective contributors and providers. Please use the Sources section in Noor to review the sources and attribution information available in the app.',
            Icons.menu_book_outlined,
          ),
          const SizedBox(height: 12),
          Text(
            'If you find Noor beneficial, please remember me in your duas.',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontStyle: FontStyle.italic,
              color: cs.primary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            l.aboutFonts,
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
          ),
        ],
      ),
    );
  }
}
