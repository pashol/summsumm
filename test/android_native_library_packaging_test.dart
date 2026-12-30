import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android packaging stages Sherpa ONNX Runtime before plugin JNI libs',
      () {
    final buildGradle = File('android/app/build.gradle.kts').readAsStringSync();

    expect(buildGradle, contains('generated/sherpaOnnxRuntimeJniLibs'));
    expect(buildGradle, contains('sherpa_onnx_android_arm64'));
  });

  test('Android packaging keeps other ABIs than arm64 out of the APK', () {
    final buildGradle = File('android/app/build.gradle.kts').readAsStringSync();

    for (final abi in ['armeabi-v7a', 'x86', 'x86_64']) {
      expect(buildGradle, contains('"lib/$abi/**"'));
    }
  });
}
