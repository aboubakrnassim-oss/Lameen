import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'multi_video_picker_method_channel.dart';

abstract class MultiVideoPickerPlatform extends PlatformInterface {
  /// Constructs a MultiVideoPickerPlatform.
  MultiVideoPickerPlatform() : super(token: _token);

  static final Object _token = Object();

  static MultiVideoPickerPlatform _instance = MethodChannelMultiVideoPicker();

  /// The default instance of [MultiVideoPickerPlatform] to use.
  ///
  /// Defaults to [MethodChannelMultiVideoPicker].
  static MultiVideoPickerPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [MultiVideoPickerPlatform] when
  /// they register themselves.
  static set instance(MultiVideoPickerPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
