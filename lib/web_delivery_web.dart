import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'delivery_types.dart';

List<web.File> _buildFiles(List<Uint8List> pngs) {
  final stamp = DateTime.now().millisecondsSinceEpoch;
  return [
    for (var i = 0; i < pngs.length; i++)
      web.File(
        <web.BlobPart>[pngs[i].toJS].toJS,
        'catalogo_${stamp}_${i + 1}.png',
        web.FilePropertyBag(type: 'image/png'),
      ),
  ];
}

/// Abre el menú nativo de compartir con los PNG adjuntos (WhatsApp, Fotos, etc.).
/// No hace `await` antes de llamar a `navigator.share` para conservar el gesto táctil.
Future<DeliveryResult> shareWebPngs(
  List<Uint8List> pngs, {
  required bool whatsapp,
}) async {
  if (pngs.isEmpty) return const DeliveryResult(DeliveryStatus.cancelled, 0);
  final navigator = web.window.navigator;
  try {
    final files = _buildFiles(pngs);
    final data = web.ShareData(
      title: 'Mi Catálogo',
      text: whatsapp ? 'Te comparto el catálogo de productos' : 'Catálogo',
      files: files.toJS,
    );
    if (!navigator.canShare(data)) {
      final count = await downloadWebPngs(pngs);
      return DeliveryResult(DeliveryStatus.downloaded, count);
    }
    final shareFuture = navigator.share(data).toDart;
    await shareFuture;
    return DeliveryResult(DeliveryStatus.shared, pngs.length);
  } catch (e) {
    final message = '$e';
    if (message.contains('AbortError')) {
      return DeliveryResult(DeliveryStatus.cancelled, pngs.length);
    }
    if (message.contains('NotAllowedError')) {
      return DeliveryResult(DeliveryStatus.gestureRequired, pngs.length);
    }
    final count = await downloadWebPngs(pngs);
    return DeliveryResult(DeliveryStatus.downloaded, count);
  }
}

Future<int> downloadWebPngs(List<Uint8List> pngs) async {
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final urls = <String>[];
  var downloaded = 0;
  for (var i = 0; i < pngs.length; i++) {
    final blob = web.Blob(
      <web.BlobPart>[pngs[i].toJS].toJS,
      web.BlobPropertyBag(type: 'image/png'),
    );
    final url = web.URL.createObjectURL(blob);
    urls.add(url);
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = 'catalogo_${stamp}_${i + 1}.png';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    downloaded++;
    if (pngs.length > 1) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  Timer(const Duration(seconds: 3), () {
    for (final url in urls) {
      web.URL.revokeObjectURL(url);
    }
  });
  return downloaded;
}
