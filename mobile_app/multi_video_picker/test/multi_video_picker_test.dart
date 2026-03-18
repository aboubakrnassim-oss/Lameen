import 'package:flutter_test/flutter_test.dart';
import 'package:multi_video_picker/multi_video_picker.dart';
import 'package:multi_video_picker/multi_video_picker_platform_interface.dart';
import 'package:multi_video_picker/multi_video_picker_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockMultiVideoPickerPlatform
    with MockPlatformInterfaceMixin
    implements MultiVideoPickerPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final MultiVideoPickerPlatform initialPlatform = MultiVideoPickerPlatform.instance;

  test('$MethodChannelMultiVideoPicker is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelMultiVideoPicker>());
  });

  test('getPlatformVersion', () async {
    MultiVideoPicker multiVideoPickerPlugin = MultiVideoPicker();
    MockMultiVideoPickerPlatform fakePlatform = MockMultiVideoPickerPlatform();
    MultiVideoPickerPlatform.instance = fakePlatform;

    expect(await multiVideoPickerPlugin.getPlatformVersion(), '42');
  });
}
