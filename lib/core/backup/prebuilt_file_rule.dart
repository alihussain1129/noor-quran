/// Prebuilt tafseer databases are copied in and verified by the loader at app
/// start. Backup and restore never read, write or delete them.
const prebuiltDbPrefix = 'prebuilt_';

/// True for any file name (not a path) in the databases folder that belongs
/// to the prebuilt loader, including SQLite sidecars.
bool isPrebuiltDbFileName(String name) => name.startsWith(prebuiltDbPrefix);
