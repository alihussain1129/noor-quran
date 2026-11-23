import 'dart:io';

import 'package:noor/core/content/tafseer_pack_file.dart';

/// Checks a tafseer pack file without touching the app or its database.
/// Usage: dart run tool/validate_tafseer_pack.dart path/to/pack.json
void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Usage: dart run tool/validate_tafseer_pack.dart <file>');
    exit(2);
  }
  final f = File(args.first);
  if (!f.existsSync()) {
    stderr.writeln('STOP: file not found: ${args.first}');
    exit(2);
  }
  try {
    final p = parseTafseerPack(f.readAsStringSync());
    stdout.writeln('VALID: ${p.title} by ${p.author}');
    stdout.writeln('  id: ${p.id}  language: ${p.language} (${p.direction})');
    stdout.writeln('  format: ${p.textFormat}');
    stdout.writeln('  source: ${p.sourceName} [${p.sourceId}]');
    stdout.writeln('  entries: ${p.entries.length}');
    stdout.writeln('  ayahs covered: ${p.ayahsCovered} of 6236');
    stdout.writeln('  sha256: ${p.checksumSha256}');
    stdout.writeln('');
    stdout.writeln('This does NOT check the licence. A pack can only be used');
    stdout.writeln('after YOU record its licence in the content registry.');
  } on InvalidTafseerPack catch (e) {
    stderr.writeln('INVALID: ${e.message}');
    exit(1);
  }
}
