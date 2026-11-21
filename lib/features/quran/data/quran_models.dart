import 'surah_names.dart';

class SurahInfo {
  const SurahInfo({required this.number, required this.ayahCount});
  final int number;
  final int ayahCount;
  String get name => surahNames[number - 1];
}

class Ayah {
  const Ayah({required this.surah, required this.number, required this.text});
  final int surah;
  final int number;
  final String text;
}
