import 'dart:ffi';
import 'dart:io';

/// libtinyasr.so is built for Android arm64 only.
bool get tinyAsrSupported =>
    Platform.isAndroid && Abi.current() == Abi.androidArm64;
