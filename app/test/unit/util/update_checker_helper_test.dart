import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/util/update_checker_helper.dart';

void main() {
  group('UpdateCheckerHelper.matchAndroidApkAsset', () {
    const sampleAssets = <Map<String, dynamic>>[
      {
        'name': 'vesec-rolling-main-android-arm64.apk',
        'browser_download_url': 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/vesec-rolling-main-android-arm64.apk',
      },
      {
        'name': 'VeSec-v1.19.31-x64.apk',
        'browser_download_url': 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.31-x64.apk',
      },
      {
        'name': 'VeSec-v1.19.31-arm64.apk',
        'browser_download_url': 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.31-arm64.apk',
      },
      {
        'name': 'VeSec-v1.19.31-Windows.zip',
        'browser_download_url': 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.31-Windows.zip',
      },
    ];

    test('prefers non-rolling versioned arm64 APK over rolling-main APK', () {
      final result = UpdateCheckerHelper.matchAndroidApkAsset(sampleAssets);
      expect(result, isNotNull);
      expect(result!.rawName, 'VeSec-v1.19.31-arm64.apk');
      expect(result.url, contains('VeSec-v1.19.31-arm64.apk'));
    });

    test('prefers exact android_asset from version.json', () {
      final customAssets = <Map<String, dynamic>>[
        ...sampleAssets,
        {
          'name': 'VeSec-v1.19.32-arm64.apk',
          'browser_download_url': 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.32-arm64.apk',
        },
      ];
      final result = UpdateCheckerHelper.matchAndroidApkAsset(
        customAssets,
        manifest: {'android_asset': 'VeSec-v1.19.32-arm64.apk'},
      );
      expect(result, isNotNull);
      expect(result!.rawName, 'VeSec-v1.19.32-arm64.apk');
    });

    test('falls back to legacy assets.androidArm64 key in version.json', () {
      final result = UpdateCheckerHelper.matchAndroidApkAsset(
        sampleAssets,
        manifest: {
          'assets': {'androidArm64': 'VeSec-v1.19.31-arm64.apk'},
        },
      );
      expect(result, isNotNull);
      expect(result!.rawName, 'VeSec-v1.19.31-arm64.apk');
    });

    test('falls back to rolling APK only when no non-rolling matching APK exists', () {
      const onlyRolling = <Map<String, dynamic>>[
        {
          'name': 'vesec-rolling-main-android-arm64.apk',
          'browser_download_url': 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/vesec-rolling-main-android-arm64.apk',
        },
      ];
      final result = UpdateCheckerHelper.matchAndroidApkAsset(onlyRolling);
      expect(result, isNotNull);
      expect(result!.rawName, 'vesec-rolling-main-android-arm64.apk');
    });

    test('returns null when only wrong-arch APKs exist', () {
      const onlyX64 = <Map<String, dynamic>>[
        {
          'name': 'VeSec-v1.19.31-x64.apk',
          'browser_download_url': 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.31-x64.apk',
        },
      ];
      final result = UpdateCheckerHelper.matchAndroidApkAsset(onlyX64);
      expect(result, isNull);
    });
  });
}
