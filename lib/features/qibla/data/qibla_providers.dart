import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Degrees clockwise from north towards the Kaaba.
double qiblaBearing(double latitude, double longitude) =>
    adhan.Qibla.qibla(adhan.Coordinates(latitude, longitude));

/// Compass heading in degrees (0 = north). Emits null when the phone has no
/// compass sensor.
final compassHeadingProvider = StreamProvider.autoDispose<double?>((ref) {
  final events = FlutterCompass.events;
  if (events == null) return Stream<double?>.value(null);
  return events.map((e) => e.heading);
});
