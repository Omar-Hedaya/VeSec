import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:test/test.dart';

void main() {
  group('getFileSortSubfolder', () {
    test('classifies documents', () {
      for (final name in ['a.pdf', 'b.DOC', 'c.docx', 'd.ppt', 'e.pptx', 'f.xls', 'g.xlsx', 'h.txt']) {
        expect(getFileSortSubfolder(name), 'Documents', reason: name);
      }
    });

    test('classifies images', () {
      for (final name in ['a.jpg', 'b.JPEG', 'c.png', 'd.webp', 'e.gif', 'f.heic']) {
        expect(getFileSortSubfolder(name), 'Images', reason: name);
      }
    });

    test('classifies videos', () {
      for (final name in ['a.mp4', 'b.MKV', 'c.mov', 'd.webm']) {
        expect(getFileSortSubfolder(name), 'Videos', reason: name);
      }
    });

    test('classifies APKs', () {
      for (final name in ['app.apk', 'split.apks', 'bundle.XAPK']) {
        expect(getFileSortSubfolder(name), 'APKs', reason: name);
      }
    });

    test('classifies archives', () {
      for (final name in ['a.zip', 'b.rar', 'c.7z', 'd.tar', 'e.gz']) {
        expect(getFileSortSubfolder(name), 'Archives', reason: name);
      }
    });

    test('falls back to Others', () {
      expect(getFileSortSubfolder('notes.md'), 'Others');
      expect(getFileSortSubfolder('README'), 'Others');
    });
  });

  group('withTypeSubfolder', () {
    test('prefixes flat filenames', () {
      expect(withTypeSubfolder('report.pdf'), 'Documents/report.pdf');
      expect(withTypeSubfolder('game.apk'), 'APKs/game.apk');
    });

    test('preserves folder transfer paths', () {
      expect(withTypeSubfolder('photos/vacation/img.jpg'), 'photos/vacation/img.jpg');
      expect(withTypeSubfolder(r'photos\img.jpg'), r'photos\img.jpg');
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
