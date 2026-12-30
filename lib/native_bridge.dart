import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'web_photo_picker.dart';

/// Comunicación con la parte nativa Android (galería, compartir y guardar fotos).
class NativeBridge {
  static const _channel = MethodChannel('catalogo_nativo');

  static Future<Map<String, String>> getDirectories() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'getDirectories',
    );
    return {
      'filesDir': result?['filesDir'] as String? ?? '',
      'cacheDir': result?['cacheDir'] as String? ?? '',
    };
  }

  static Future<String?> pickImagePath() {
    if (kIsWeb) return pickWebPhotoDataUrl();
    return _channel.invokeMethod<String>('pickImage');
  }

  static Future<void> shareImages(List<String> paths, {bool whatsapp = false}) {
    return _channel.invokeMethod<void>('shareImages', {
      'paths': paths,
      'whatsapp': whatsapp,
    });
  }

  static Future<int> saveToGallery(List<String> paths) async {
    final count = await _channel.invokeMethod<int>('saveToGallery', {
      'paths': paths,
    });
    return count ?? 0;
  }
}
