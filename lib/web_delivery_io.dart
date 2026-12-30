import 'dart:typed_data';

import 'delivery_types.dart';

Future<DeliveryResult> shareWebPngs(
  List<Uint8List> pngs, {
  required bool whatsapp,
}) async {
  throw UnsupportedError('Compartir web solo está disponible en el navegador');
}

Future<int> downloadWebPngs(List<Uint8List> pngs) async {
  throw UnsupportedError('Descargar web solo está disponible en el navegador');
}
