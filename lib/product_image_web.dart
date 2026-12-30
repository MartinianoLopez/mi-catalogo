import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

final Map<String, Uint8List> _memoryCache = {};

ImageProvider? productImageProvider(String? imagePath) {
  if (imagePath == null || imagePath.isEmpty) return null;
  if (!imagePath.startsWith('data:')) return null;
  final comma = imagePath.indexOf(',');
  if (comma < 0) return null;
  final cached = _memoryCache[imagePath];
  if (cached != null) return MemoryImage(cached);
  try {
    final bytes = base64Decode(imagePath.substring(comma + 1));
    if (_memoryCache.length > 120) _memoryCache.clear();
    _memoryCache[imagePath] = bytes;
    return MemoryImage(bytes);
  } catch (_) {
    return null;
  }
}
