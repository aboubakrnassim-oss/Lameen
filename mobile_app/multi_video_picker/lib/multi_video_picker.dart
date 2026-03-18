// You have generated a new plugin project without specifying the `--platforms`
// flag. A plugin project with no platform support was generated. To add a
// platform, run `flutter create -t plugin --platforms <platforms> .` under the
// same directory. You can also find a detailed instruction on how to add
// platforms in the `pubspec.yaml` at
// https://flutter.dev/to/pubspec-plugin-platforms.

import 'dart:async';
import 'package:flutter/services.dart';

class MultiVideoPickerResult {
  final List<String> uris;

  MultiVideoPickerResult(this.uris);
}

class MultiVideoPicker {
  static const MethodChannel _channel = MethodChannel('multi_video_picker');

  /// Ouvre la galerie et permet de sélectionner plusieurs vidéos.
  /// Retourne une liste d'URI (Android: content://..., iOS: file://...).
  static Future<MultiVideoPickerResult?> pickVideos() async {
    final result = await _channel.invokeMethod<List<dynamic>>('pickVideos');
    if (result == null) return null;

    final uris = result.whereType<String>().toList();
    if (uris.isEmpty) return null;

    return MultiVideoPickerResult(uris);
  }

  /// Récupère la version de la plateforme (méthode utilisée dans le test d'intégration).
  Future<String?> getPlatformVersion() async {
    final version = await _channel.invokeMethod<String>('getPlatformVersion');
    return version;
  }
}
