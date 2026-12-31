import 'package:flutter/material.dart';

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
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _lat.dispose();
    _lon.dispose();
    super.dispose();
  }

  void _pick((String, double, double) c) {
    setState(() {
      _lat.text = c.$2.toString();
      _lon.text = c.$3.toString();
      _error = null;
    });
  }

  void _save() {
    final lat = double.tryParse(_lat.text.trim());
    final lon = double.tryParse(_lon.text.trim());
    if (lat == null || lon == null) {
      setState(() => _error = 'Enter both numbers, for example 31.5204.');
      return;
    }
    if (!lat.isFinite ||
        !lon.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      setState(
        () => _error = 'Enter finite coordinates: latitude -90 to 90, longitude -180 to 180.',
      );
      return;
    }
    Navigator.of(context).pop((lat, lon));
  }

  @override
  Widget build(BuildContext context) {
    const keyboard = TextInputType.numberWithOptions(
      signed: true,
      decimal: true,
    );
    return AlertDialog(
      title: const Text('Set location manually'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pick a nearby city, or type your coordinates.'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in manualLocationCities)
                  ActionChip(label: Text(c.$1), onPressed: () => _pick(c)),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _lat,
              keyboardType: keyboard,
              decoration: const InputDecoration(labelText: 'Latitude'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _lon,
              keyboardType: keyboard,
              decoration: const InputDecoration(labelText: 'Longitude'),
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
              'City values are approximate centres. Stays on this phone.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
