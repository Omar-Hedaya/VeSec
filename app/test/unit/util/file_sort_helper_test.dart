import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:test/test.dart';

void main() {
  group('getFileSortSubfolder', () {
    test('classifies documents', () {
      for (final name in ['a.pdf', 'b.DOC', 'c.docx', 'd.ppt', 'e.pptx', 'f.xls', 'g.xlsx', 'h.txt', 'i.csv', 'j.md', 'k.rtf']) {
        expect(getFileSortSubfolder(name), 'Docs', reason: name);
      }
    });

    test('classifies images', () {
      for (final name in ['a.jpg', 'b.JPEG', 'c.png', 'd.webp', 'e.gif', 'f.bmp', 'g.heic', 'h.svg']) {
        expect(getFileSortSubfolder(name), 'Images', reason: name);
      }
    });

    test('classifies videos', () {
      for (final name in ['a.mp4', 'b.MKV', 'c.mov', 'd.avi', 'e.webm', 'f.3gp', 'g.flv']) {
        expect(getFileSortSubfolder(name), 'Videos', reason: name);
      }
    });

    test('classifies audio', () {
      for (final name in ['a.mp3', 'b.M4A', 'c.wav', 'd.flac', 'e.ogg', 'f.aac', 'g.opus']) {
        expect(getFileSortSubfolder(name), 'Audio', reason: name);
      }
    });

    test('classifies apps', () {
      for (final name in ['app.apk', 'split.apks', 'bundle.XAPK', 'setup.exe', 'pkg.msi', 'app.dmg', 'app.deb', 'tool.appimage']) {
        expect(getFileSortSubfolder(name), 'App', reason: name);
      }
    });

    test('classifies archives', () {
      for (final name in ['a.zip', 'b.rar', 'c.7z', 'd.tar', 'e.gz', 'f.bz2', 'g.xz']) {
        expect(getFileSortSubfolder(name), 'Archives', reason: name);
      }
    });

    test('falls back to Other', () {
      expect(getFileSortSubfolder('data.bin'), 'Other');
      expect(getFileSortSubfolder('README'), 'Other');
    });
  });

  group('withTypeSubfolder', () {
    test('prefixes flat filenames', () {
      expect(withTypeSubfolder('report.pdf'), 'Docs/report.pdf');
      expect(withTypeSubfolder('game.apk'), 'App/game.apk');
    });

    test('preserves folder transfer paths', () {
      expect(withTypeSubfolder('photos/vacation/img.jpg'), 'photos/vacation/img.jpg');
      expect(withTypeSubfolder(r'photos\img.jpg'), r'photos\img.jpg');
    });
  });

  group('resolveVeSecRootPath', () {
    test('appends VeSec to non-VeSec base directory', () {
      expect(resolveVeSecRootPath('/storage/emulated/0/Download'), '/storage/emulated/0/Download/VeSec');
      expect(resolveVeSecRootPath('/storage/emulated/0/Download/'), '/storage/emulated/0/Download/VeSec');
    });

    test('does not duplicate VeSec/VeSec case-insensitively', () {
      expect(resolveVeSecRootPath('/storage/emulated/0/Download/VeSec'), '/storage/emulated/0/Download/VeSec');
      expect(resolveVeSecRootPath('/storage/emulated/0/Download/vesec/'), '/storage/emulated/0/Download/vesec');
    });

    test('leaves content URIs untouched', () {
      const uri = 'content://com.android.externalstorage.documents/tree/primary%3ADownload';
      expect(resolveVeSecRootPath(uri), uri);
    });
  });

  group('isExecutableOrApkFile', () {
    test('detects APK and executable extensions', () {
      expect(isExecutableOrApkFile('localsend.apk'), isTrue);
      expect(isExecutableOrApkFile('bundle.XAPK'), isTrue);
      expect(isExecutableOrApkFile('installer.exe'), isTrue);
      expect(isExecutableOrApkFile('script.sh'), isTrue);
      expect(isExecutableOrApkFile('photo.jpg'), isFalse);
      expect(isExecutableOrApkFile('notes.pdf'), isFalse);
    });
  });
}
