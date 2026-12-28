import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final _logger = Logger('ImagePrivacyHelper');

const _modernImageExtensions = {'.heic', '.heif', '.webp'};
const _exifSupportedExtensions = {'.jpg', '.jpeg', '.png', '.webp', '.heic', '.heif'};

/// Returns a processed [CrossFile] when [stripExif] or [convertModernToJpg] is enabled,
/// or the original [file] if no processing is needed or decoding fails.
///
/// Re-encoding via `package:image` naturally drops EXIF/GPS/camera metadata tags.
/// Temporary files are written to the OS temp directory and cleaned up automatically
/// after the transfer finishes.
Future<CrossFile> processImageBeforeSend({
  required CrossFile file,
  required bool stripExif,
  required bool convertModernToJpg,
}) async {
  if (!stripExif && !convertModernToJpg) {
    return file;
  }
  if (file.fileType != FileType.image) {
    return file;
  }

  final ext = p.extension(file.name).toLowerCase();
  final shouldConvert = convertModernToJpg && _modernImageExtensions.contains(ext);
  final shouldStrip = stripExif && _exifSupportedExtensions.contains(ext);
  if (!shouldConvert && !shouldStrip) {
    return file;
  }

  try {
    final Uint8List? rawBytes;
    if (file.bytes != null) {
      rawBytes = Uint8List.fromList(file.bytes!);
    } else if (file.path != null) {
      final f = File(file.path!);
      if (!await f.exists()) return file;
      rawBytes = await f.readAsBytes();
    } else {
      return file;
    }

    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      _logger.warning('Could not decode ${file.name}; sending original file.');
      return file;
    }

    // Drop any parsed EXIF container before encoding.
    decoded.exif.clear();

    final bool outputAsJpg = shouldConvert || ext == '.jpg' || ext == '.jpeg';
    final Uint8List encoded = outputAsJpg
        ? Uint8List.fromList(img.encodeJpg(decoded, quality: 92))
        : Uint8List.fromList(img.encodePng(decoded));

    final newName = shouldConvert ? '${p.basenameWithoutExtension(file.name)}.jpg' : file.name;

    if (file.bytes != null) {
      return file.copyWith(
        name: newName,
        size: encoded.length,
        bytes: encoded,
      );
    }

    final tempDir = await getTemporaryDirectory();
    final tempPath = p.join(tempDir.path, 'ls_img_${DateTime.now().microsecondsSinceEpoch}_$newName');
    await File(tempPath).writeAsBytes(encoded, flush: true);

    return file.copyWith(
      name: newName,
      size: encoded.length,
      path: tempPath,
    );
  } catch (e) {
    _logger.warning('Image processing failed for ${file.name}; sending original file.', e);
    return file;
  }
}
