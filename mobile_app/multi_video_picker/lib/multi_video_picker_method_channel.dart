import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'multi_video_picker_platform_interface.dart';

/// An implementation of [MultiVideoPickerPlatform] that uses method channels.
class MethodChannelMultiVideoPicker extends MultiVideoPickerPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('multi_video_picker');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }
}
