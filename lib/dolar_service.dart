import 'dart:convert';

import 'http_get.dart';

class DolarBlueInfo {
  final double venta;
  final DateTime? fechaActualizacion;

  const DolarBlueInfo({required this.venta, this.fechaActualizacion});

  static DolarBlueInfo fromJsonBody(String body) {
    final items = jsonDecode(body) as List<dynamic>;
    final blue = items.firstWhere(
      (item) => item is Map && item['casa'] == 'blue',
      orElse: () =>
          throw Exception('No vino la cotización blue en la respuesta'),
    ) as Map<String, dynamic>;

    final venta = (blue['venta'] as num?)?.toDouble();
    if (venta == null || venta <= 0) {
      throw Exception('Valor de dólar blue inválido');
    }

    DateTime? fecha;
    final rawFecha = blue['fechaActualizacion'] as String?;
    if (rawFecha != null) {
      fecha = DateTime.tryParse(rawFecha)?.toLocal();
    }
    return DolarBlueInfo(venta: venta, fechaActualizacion: fecha);
  }
}

/// Consulta la cotización del dólar blue (venta) en la API pública dolarapi.com.
class DolarService {
  static final Uri _endpoint = Uri.parse('https://dolarapi.com/v1/dolares');

  static Future<DolarBlueInfo> fetchBlueVenta() async {
    final response = await httpGetString(_endpoint);
    if (response.statusCode != 200) {
      throw Exception('La API respondió con estado ${response.statusCode}');
    }
    return DolarBlueInfo.fromJsonBody(response.body);
  }
}
