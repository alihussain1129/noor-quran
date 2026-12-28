import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';
import '../../../core/content/script_editions.dart';

enum ReadingMode { continuous, ayahByAyah }

class ReaderSettings {
  const ReaderSettings({
    this.arabicSize = defaultArabicSize,
    this.lineHeight = defaultLineHeight,
    this.mode = ReadingMode.continuous,
    this.wordHighlightEnabled = true,
    this.scriptEditionId = tanzilEditionId,
  });

  static const double minArabicSize = 20;
  static const double maxArabicSize = 44;
  static const double defaultArabicSize = 26;
  static const double minLineHeight = 1.5;
  static const double maxLineHeight = 3.0;
  static const double defaultLineHeight = 2.0;

  final double arabicSize;
  final double lineHeight;
  final ReadingMode mode;
  final bool wordHighlightEnabled;
  final String scriptEditionId;

  ReaderSettings copyWith({
    double? arabicSize,
    double? lineHeight,
    ReadingMode? mode,
    bool? wordHighlightEnabled,
    String? scriptEditionId,
  }) => ReaderSettings(
    arabicSize: arabicSize ?? this.arabicSize,
    lineHeight: lineHeight ?? this.lineHeight,
    mode: mode ?? this.mode,
    wordHighlightEnabled: wordHighlightEnabled ?? this.wordHighlightEnabled,
    scriptEditionId: scriptEditionId ?? this.scriptEditionId,
  );
}

class ReaderSettingsNotifier extends Notifier<ReaderSettings> {
  static const _kSize = 'reader.arabic_size';
  static const _kHeight = 'reader.line_height';
  static const _kMode = 'reader.mode';
  static const _kWordHighlight = 'reader.word_highlight_enabled';
  static const _kScriptEdition = 'reader.script_edition_id';

  @override
  ReaderSettings build() {
    final p = ref.read(sharedPrefsProvider);
    final size = p.getDouble(_kSize) ?? ReaderSettings.defaultArabicSize;
    final height = p.getDouble(_kHeight) ?? ReaderSettings.defaultLineHeight;
    final modeIndex = p.getInt(_kMode);
    final validMode =
        modeIndex != null &&
        modeIndex >= 0 &&
        modeIndex < ReadingMode.values.length;
    return ReaderSettings(
      arabicSize: size
          .clamp(ReaderSettings.minArabicSize, ReaderSettings.maxArabicSize)
          .toDouble(),
      lineHeight: height
          .clamp(ReaderSettings.minLineHeight, ReaderSettings.maxLineHeight)
          .toDouble(),
      mode: validMode ? ReadingMode.values[modeIndex] : ReadingMode.continuous,
      wordHighlightEnabled: p.getBool(_kWordHighlight) ?? true,
      scriptEditionId: p.getString(_kScriptEdition) ?? tanzilEditionId,
    );
  }

  Future<void> setArabicSize(double v) async {
    final c = v
        .clamp(ReaderSettings.minArabicSize, ReaderSettings.maxArabicSize)
        .toDouble();
    state = state.copyWith(arabicSize: c);
    await ref.read(sharedPrefsProvider).setDouble(_kSize, c);
  }

  Future<void> setLineHeight(double v) async {
    final c = v
        .clamp(ReaderSettings.minLineHeight, ReaderSettings.maxLineHeight)
        .toDouble();
    state = state.copyWith(lineHeight: c);
    await ref.read(sharedPrefsProvider).setDouble(_kHeight, c);
  }

  Future<void> setWordHighlightEnabled(bool enabled) async {
    state = state.copyWith(wordHighlightEnabled: enabled);
    await ref.read(sharedPrefsProvider).setBool(_kWordHighlight, enabled);
  }

  Future<void> setScriptEdition(String editionId) async {
    state = state.copyWith(scriptEditionId: editionId);
    await ref.read(sharedPrefsProvider).setString(_kScriptEdition, editionId);
  }

  Future<void> setMode(ReadingMode m) async {
    state = state.copyWith(mode: m);
    await ref.read(sharedPrefsProvider).setInt(_kMode, m.index);
  }
}

final readerSettingsProvider =
    NotifierProvider<ReaderSettingsNotifier, ReaderSettings>(
      ReaderSettingsNotifier.new,
    );
