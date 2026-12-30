import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

final Map<String, Uint8List> _memoryCache = {};

ImageProvider? productImageProvider(String? imagePath) {
  if (imagePath == null || imagePath.isEmpty) return null;
  if (imagePath.startsWith('data:')) {
    final comma = imagePath.indexOf(',');
    if (comma < 0) return null;
    return MemoryImage(_decodeDataUrl(imagePath, comma));
  }
  return FileImage(File(imagePath));
}

Uint8List _decodeDataUrl(String value, int comma) {
  final cached = _memoryCache[value];
  if (cached != null) return cached;
  final bytes = base64Decode(value.substring(comma + 1));
  if (_memoryCache.length > 120) _memoryCache.clear();
  _memoryCache[value] = bytes;
  return bytes;
}
