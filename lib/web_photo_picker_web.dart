import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

/// Abre Fotos o Cámara del dispositivo, reduce la foto a máximo 1000 px
/// y devuelve un data URL JPEG listo para guardar localmente en IndexedDB.
Future<String?> pickWebPhotoDataUrl() {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*';
  input.style.display = 'none';
  web.document.body?.append(input);

  final completer = Completer<String?>();
  var handlingFile = false;
  Timer? focusTimer;
  late final JSFunction changeListener;
  late final JSFunction cancelListener;
  late final JSFunction focusListener;

  void finish(String? result) {
    if (completer.isCompleted) return;
    focusTimer?.cancel();
    input.removeEventListener('change', changeListener);
    input.removeEventListener('cancel', cancelListener);
    web.window.removeEventListener('focus', focusListener);
    input.remove();
    completer.complete(result);
  }

  Future<void> processSelectedFile() async {
    final files = input.files;
    final file = files != null && files.length > 0 ? files.item(0) : null;
    if (file == null) {
      finish(null);
      return;
    }
    handlingFile = true;
    final objectUrl = web.URL.createObjectURL(file);
    try {
      final image = web.HTMLImageElement();
      final loaded = Completer<void>();
      image.onload = ((web.Event _) {
        if (!loaded.isCompleted) loaded.complete();
      }).toJS;
      image.onerror = ((web.Event _) {
        if (!loaded.isCompleted) {
          loaded.completeError(StateError('No se pudo leer la foto'));
        }
      }).toJS;
      image.src = objectUrl;
      await loaded.future.timeout(const Duration(seconds: 20));

      final naturalW = image.naturalWidth;
      final naturalH = image.naturalHeight;
      if (naturalW <= 0 || naturalH <= 0) {
        throw StateError('Dimensiones de foto inválidas');
      }
      final scale = math.min(1.0, 1000 / math.max(naturalW, naturalH));
      final targetW = math.max(1, (naturalW * scale).round());
      final targetH = math.max(1, (naturalH * scale).round());

      final canvas = web.HTMLCanvasElement()
        ..width = targetW
        ..height = targetH;
      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
      ctx.fillStyle = '#FFFFFF'.toJS;
      ctx.fillRect(0, 0, targetW, targetH);
      ctx.drawImage(image, 0, 0, targetW, targetH);
      final dataUrl = canvas.toDataURL('image/jpeg', 0.85.toJS);
      finish(dataUrl);
    } catch (_) {
      finish(null);
    } finally {
      web.URL.revokeObjectURL(objectUrl);
    }
  }

  changeListener = ((web.Event _) {
    unawaited(processSelectedFile());
  }).toJS;
  cancelListener = ((web.Event _) => finish(null)).toJS;
  focusListener = ((web.Event _) {
    focusTimer?.cancel();
    focusTimer = Timer(const Duration(milliseconds: 900), () {
      final files = input.files;
      final hasFile = files != null && files.length > 0;
      if (!handlingFile && !hasFile) finish(null);
    });
  }).toJS;

  input.addEventListener('change', changeListener);
  input.addEventListener('cancel', cancelListener);
  web.window.addEventListener('focus', focusListener);
  input.click();
  return completer.future;
}
