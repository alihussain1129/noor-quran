import 'package:sqflite/sqflite.dart';

import 'duas_pack_installer.dart';

const bundledQuranicDuasAsset = 'assets/duas/quranic_duas.json';
const bundledHadithDuasAsset = 'assets/duas/hadith_duas.json';

/// Installs Noor's checked-in starter dua libraries into the local database.
/// Pending licence status remains visible; this does not clear redistribution.
Future<List<DuasInstallResult>> installBundledDuas(
  Database db, {
  required Future<String> Function(String asset) loadAsset,
}) async {
  const assets = [bundledQuranicDuasAsset, bundledHadithDuasAsset];
  final results = <DuasInstallResult>[];
  for (final asset in assets) {
    try {
      final changed = await DuasPackInstaller.install(
        db,
        await loadAsset(asset),
        allowUncleared: true,
      );
      results.add(DuasInstallResult(
        asset.split('/').last,
        true,
        changed ? 'Installed.' : 'Already installed.',
      ));
    } catch (error) {
      results.add(DuasInstallResult(
        asset.split('/').last,
        false,
        'Install failed: $error',
      ));
    }
  }
  return results;
}
