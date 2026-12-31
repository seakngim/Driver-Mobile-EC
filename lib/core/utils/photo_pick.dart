import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'photo_pick_stub.dart' if (dart.library.js_interop) 'photo_pick_web.dart' as impl;

/// Real photo sources — the browser's file picker and the device camera
/// (getUserMedia). On web only; elsewhere [supported] is false and the app
/// keeps its mock camera / gallery screens.
abstract final class PhotoPicker {
  static bool get supported => impl.supported;

  /// Opens the system file picker for one image (Photos / Files / Drive…).
  /// [camera] = ask phones to open the camera instead (capture="user").
  /// Null when the driver cancels.
  static Future<Uint8List?> pickFile({bool camera = false}) => impl.pickFile(camera: camera);

  /// Live camera for the Take photo screen.
  static LiveCamera createCamera() => impl.createCamera();

  /// Checks a picked file is a usable photo. Returns null when OK, else the
  /// English message to show.
  static Future<String?> validate(Uint8List bytes) async {
    if (bytes.lengthInBytes > maxBytes) return 'Photo is too large · max 10 MB';
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final w = frame.image.width, h = frame.image.height;
      frame.image.dispose();
      if (w < minSide || h < minSide) return 'Photo is too small · use one at least 400 × 400 px';
      return null;
    } catch (_) {
      return 'That file isn’t a photo we can read · use JPG or PNG';
    }
  }

  static const maxBytes = 10 * 1024 * 1024;
  static const minSide = 400;
}

enum CameraStart { ok, denied, noCamera, failed }

/// A live camera preview (web: a <video> element inside the Flutter page).
abstract class LiveCamera {
  /// Asks for camera permission (first time) and starts the preview.
  Future<CameraStart> start({required bool front});

  /// The preview, sized by its parent (cover-fit, mirrored for the selfie camera).
  Widget view();

  /// The current frame as JPEG (mirrored like the preview for the front camera).
  Future<Uint8List?> capture();

  /// Turns the camera off (light goes out).
  void stop();
}
