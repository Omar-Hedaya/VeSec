import 'dart:io';

import 'package:archive/archive.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final _logger = Logger('FolderZipHelper');

/// Compresses all files inside [directoryPath] into a temporary `.zip` file in the OS
/// temp directory and returns it as a [CrossFile].
///
/// The temporary archive is cleaned up automatically after the transfer finishes or fails
/// by the existing `ClearCacheAction`.
Future<CrossFile?> zipDirectoryToTempFile(String directoryPath) async {
  try {
    final rootDir = Directory(directoryPath);
    if (!await rootDir.exists()) {
      return null;
    }

    final folderName = p.basename(directoryPath);
    final archive = Archive();

    await for (final entity in rootDir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        final relativePath = p.relative(entity.path, from: directoryPath).replaceAll('\\', '/');
        final bytes = await entity.readAsBytes();
        archive.addFile(ArchiveFile(relativePath, bytes.length, bytes));
      }
    }

    final encoded = ZipEncoder().encode(archive);
    final tempDir = await getTemporaryDirectory();
    final zipName = '$folderName.zip';
    final zipPath = p.join(tempDir.path, 'ls_zip_${DateTime.now().microsecondsSinceEpoch}_$zipName');
    final zipFile = File(zipPath);
    await zipFile.writeAsBytes(encoded, flush: true);

    return CrossFile(
      name: zipName,
      fileType: FileType.other,
      size: encoded.length,
      thumbnail: null,
      asset: null,
      path: zipPath,
      bytes: null,
      lastModified: null,
      lastAccessed: null,
    );
  } catch (e) {
    _logger.warning('Failed to zip directory $directoryPath', e);
    return null;
  }
}
