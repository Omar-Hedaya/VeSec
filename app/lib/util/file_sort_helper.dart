import 'dart:io';

import 'package:path/path.dart' as p;

/// Ordered list of categorized subfolders automatically created inside `VeSec/`.
const List<String> vesecCategoryFolders = [
  'Images',
  'Videos',
  'Audio',
  'Docs',
  'Archives',
  'App',
  'Other',
];

const _imageExtensions = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.heic', '.svg'};
const _videoExtensions = {'.mp4', '.mkv', '.mov', '.avi', '.webm', '.3gp', '.flv'};
const _audioExtensions = {'.mp3', '.m4a', '.wav', '.flac', '.ogg', '.aac', '.opus'};
const _documentExtensions = {'.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.txt', '.csv', '.md', '.rtf'};
const _archiveExtensions = {'.zip', '.rar', '.7z', '.tar', '.gz', '.bz2', '.xz'};
const _appExtensions = {'.apk', '.apks', '.xapk', '.exe', '.msi', '.dmg', '.deb', '.appimage'};
const _executableOrApkExtensions = {
  '.apk',
  '.apks',
  '.xapk',
  '.exe',
  '.msi',
  '.dmg',
  '.sh',
  '.bat',
  '.cmd',
  '.appimage',
};

/// Returns the subfolder name for [fileName] based on its extension.
String getFileSortSubfolder(String fileName) {
  final ext = p.extension(fileName).toLowerCase();
  if (_imageExtensions.contains(ext)) return 'Images';
  if (_videoExtensions.contains(ext)) return 'Videos';
  if (_audioExtensions.contains(ext)) return 'Audio';
  if (_documentExtensions.contains(ext)) return 'Docs';
  if (_archiveExtensions.contains(ext)) return 'Archives';
  if (_appExtensions.contains(ext)) return 'App';
  return 'Other';
}

/// Prefixes [fileName] with its file-type subfolder unless it already contains
/// a directory component (preserving folder transfer structure).
String withTypeSubfolder(String fileName) {
  if (fileName.contains('/') || fileName.contains('\\')) {
    return fileName;
  }
  return '${getFileSortSubfolder(fileName)}/$fileName';
}

/// Normalizes [basePath] to end in a single `VeSec` folder (case-insensitive check),
/// preventing duplicate `VeSec/VeSec` nesting. Leaves `content://` URIs untouched.
String resolveVeSecRootPath(String basePath) {
  final trimmed = basePath.trim();
  if (trimmed.isEmpty || trimmed.startsWith('content://')) {
    return trimmed;
  }
  var normalized = trimmed.replaceAll('\\', '/');
  while (normalized.length > 1 && normalized.endsWith('/')) {
    normalized = normalized.substring(0, normalized.length - 1);
  }
  if (p.basename(normalized).toLowerCase() == 'vesec') {
    return normalized;
  }
  return '$normalized/VeSec';
}

/// Ensures `VeSec/` and all category subfolders exist on disk (no-op for `content://` URIs).
Future<void> ensureVeSecSubfolders(String vesecRootPath) async {
  if (vesecRootPath.trim().isEmpty || vesecRootPath.startsWith('content://')) {
    return;
  }
  for (final folder in vesecCategoryFolders) {
    try {
      await Directory('$vesecRootPath/$folder').create(recursive: true);
    } catch (_) {
      // Ignore permission/Scoped Storage errors; Android MediaStore handles creation on write.
    }
  }
}

/// Resolves the target save directory inside `VeSec/` (with category subfolder when [autoSort] is true)
/// and ensures it exists before saving.
Future<String> resolveVeSecSaveDirectory({
  required String basePath,
  required bool autoSort,
  String? category,
  String? fileName,
}) async {
  final root = resolveVeSecRootPath(basePath);
  if (root.startsWith('content://')) {
    return root;
  }
  final subfolder = autoSort ? (category ?? (fileName != null ? getFileSortSubfolder(fileName) : 'Other')) : null;
  final target = subfolder != null ? '$root/$subfolder' : root;
  try {
    await Directory(target).create(recursive: true);
  } catch (_) {}
  return target;
}

/// Returns `true` when [fileName] is an Android package or executable file.
bool isExecutableOrApkFile(String fileName) {
  final ext = p.extension(fileName).toLowerCase();
  return _executableOrApkExtensions.contains(ext);
}
