import 'package:flutter/material.dart';

import '../../../core/localization/generated/app_localizations.dart';

/// Approximate city-centre coordinates, so prayer times still work when the
/// phone cannot give a GPS or network fix. Edit or extend as needed.
const manualLocationCities = <(String, double, double)>[
  ('Lahore', 31.5204, 74.3587),
  ('Karachi', 24.8607, 67.0011),
  ('Islamabad', 33.6844, 73.0479),
  ('Rawalpindi', 33.5651, 73.0169),
  ('Faisalabad', 31.4504, 73.1350),
  ('Multan', 30.1575, 71.5249),
  ('Peshawar', 34.0151, 71.5805),
  ('Quetta', 30.1798, 66.9750),
];

/// Asks for a location by hand. Returns (latitude, longitude), or null when
/// the person cancels. Nothing is stored or sent anywhere by this dialog.
Future<(double, double)?> showManualLocationDialog(BuildContext context) {
  return showDialog<(double, double)?>(
    context: context,
    builder: (_) => const _ManualLocationDialog(),
  );
}

class _ManualLocationDialog extends StatefulWidget {
  const _ManualLocationDialog();

  @override
  State<_ManualLocationDialog> createState() => _ManualLocationDialogState();
}

class _ManualLocationDialogState extends State<_ManualLocationDialog> {
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  void _pick((String, double, double) city) {
    setState(() {
      _latitude.text = city.$2.toString();
      _longitude.text = city.$3.toString();
      _error = null;
    });
  }

  void _save(AppLocalizations l) {
    final latitude = double.tryParse(_latitude.text.trim());
    final longitude = double.tryParse(_longitude.text.trim());
    if (latitude == null || longitude == null) {
      setState(() => _error = l.prayerManualCoordinatesError);
      return;
    }
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      setState(() => _error = l.prayerManualCoordinatesRangeError);
      return;
    }
    Navigator.of(context).pop((latitude, longitude));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const keyboard = TextInputType.numberWithOptions(
      signed: true,
      decimal: true,
    );
    return AlertDialog(
      title: Text(l.prayerManualLocationTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.prayerManualLocationPrompt),
            const SizedBox(height: NoorDialogSpacing.gap),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final city in manualLocationCities)
                  ActionChip(
                    label: Text(city.$1),
                    onPressed: () => _pick(city),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _latitude,
              keyboardType: keyboard,
              decoration: InputDecoration(labelText: l.prayerLatitude),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _longitude,
              keyboardType: keyboard,
              decoration: InputDecoration(labelText: l.prayerLongitude),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              l.prayerManualLocationNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.readerCancel),
        ),
        FilledButton(onPressed: () => _save(l), child: Text(l.readerGo)),
      ],
    );
  }
}

abstract final class NoorDialogSpacing {
  static const double gap = 12;
}
