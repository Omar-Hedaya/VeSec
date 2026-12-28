import 'package:path/path.dart' as p;

const _documentExtensions = {'.pdf', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.txt'};
const _imageExtensions = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.heic'};
const _videoExtensions = {'.mp4', '.mkv', '.mov', '.webm'};
const _apkExtensions = {'.apk', '.apks', '.xapk'};
const _archiveExtensions = {'.zip', '.rar', '.7z', '.tar', '.gz'};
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
  if (_documentExtensions.contains(ext)) return 'Documents';
  if (_imageExtensions.contains(ext)) return 'Images';
  if (_videoExtensions.contains(ext)) return 'Videos';
  if (_apkExtensions.contains(ext)) return 'APKs';
  if (_archiveExtensions.contains(ext)) return 'Archives';
  return 'Others';
}

/// Prefixes [fileName] with its file-type subfolder unless it already contains
/// a directory component (preserving folder transfer structure).
String withTypeSubfolder(String fileName) {
  if (fileName.contains('/') || fileName.contains('\\')) {
    return fileName;
  }
  return '${getFileSortSubfolder(fileName)}/$fileName';
}

/// Returns `true` when [fileName] is an Android package or executable file.
bool isExecutableOrApkFile(String fileName) {
  final ext = p.extension(fileName).toLowerCase();
  return _executableOrApkExtensions.contains(ext);
}
