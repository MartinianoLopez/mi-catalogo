import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'catalog_storage.dart';
import 'dolar_service.dart';

export 'native_bridge.dart';

/// Convierte texto ingresado por el usuario (ej: "12.500" o "12500,50") a número.
/// Acepta puntos de miles y coma decimal, que es el formato argentino habitual.
double? parseArsPrice(String input) {
  var s = input.trim().replaceAll(r'$', '').replaceAll(RegExp(r'\s+'), '');
  s = s.replaceAll(RegExp(r'[^0-9.,-]'), '');
  if (s.isEmpty) {
    return null;
  }

  String normalized;
  if (s.contains(',')) {
    final lastComma = s.lastIndexOf(',');
    final intPart = s
        .substring(0, lastComma)
        .replaceAll('.', '')
        .replaceAll(',', '');
    final decPart = s
        .substring(lastComma + 1)
        .replaceAll(RegExp(r'[^0-9]'), '');
    normalized = '$intPart.${decPart.isEmpty ? '0' : decPart}';
  } else {
    final dots = '.'.allMatches(s).length;
    if (dots > 1) {
      normalized = s.replaceAll('.', '');
    } else if (dots == 1) {
      final parts = s.split('.');
      final looksThousands = parts[1].length == 3 && parts[0].isNotEmpty;
      normalized = looksThousands ? parts.join() : s;
    } else {
      normalized = s;
    }
  }

  final value = double.tryParse(normalized);
  if (value == null || value.isNaN || value.isInfinite || value < 0) {
    return null;
  }
  return value;
}

/// Formatea el número sin símbolo, con puntos de miles y coma decimal: 12.500,50.
String formatArsNumber(double value) {
  final hasCents = (value - value.roundToDouble()).abs() > 0.0001;
  final fixed = value.abs().toStringAsFixed(hasCents ? 2 : 0);
  final parts = fixed.split('.');
  final intPart = parts[0];
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buffer.write('.');
    buffer.write(intPart[i]);
  }
  if (hasCents) buffer.write(',${parts[1]}');
  return buffer.toString();
}

/// Precio siempre en pesos argentinos, por ejemplo $12.500.
String formatArs(double value) => '\$${formatArsNumber(value)}';

/// Redondea al múltiplo de 1.000 más cercano (12.500 pasa a 13.000).
double roundArsThousands(double value) => (value / 1000).round() * 1000;

class Product {
  final String id;
  final String name;
  final double price;
  final String detail;
  final String? imagePath;
  final bool sinStock;

  const Product({
    required this.id,
    required this.name,
    required this.price,
    this.detail = '',
    this.imagePath,
    this.sinStock = false,
  });

  Product copyWith({
    String? name,
    double? price,
    String? detail,
    String? imagePath,
    bool? sinStock,
    bool clearImage = false,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      price: price ?? this.price,
      detail: detail ?? this.detail,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      sinStock: sinStock ?? this.sinStock,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'detail': detail,
    'imagePath': imagePath,
    'sinStock': sinStock,
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    price: json['price'] is num
        ? (json['price'] as num).toDouble()
        : (parseArsPrice(json['price'] as String? ?? '') ?? 0),
    detail: json['detail'] as String? ?? '',
    imagePath: json['imagePath'] as String?,
    sinStock: json['sinStock'] as bool? ?? false,
  );
}

class CatalogData {
  final String businessName;
  final String subtitle;
  final int accentColorValue;
  final bool roundToThousands;
  final double? dolarAnterior;
  final double? ultimoDolarConsultado;
  final List<Product> products;

  const CatalogData({
    required this.businessName,
    required this.subtitle,
    required this.accentColorValue,
    this.roundToThousands = false,
    this.dolarAnterior,
    this.ultimoDolarConsultado,
    required this.products,
  });

  Color get accentColor => Color(accentColorValue);

  CatalogData copyWith({
    String? businessName,
    String? subtitle,
    int? accentColorValue,
    bool? roundToThousands,
    double? dolarAnterior,
    double? ultimoDolarConsultado,
    List<Product>? products,
  }) {
    return CatalogData(
      businessName: businessName ?? this.businessName,
      subtitle: subtitle ?? this.subtitle,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      roundToThousands: roundToThousands ?? this.roundToThousands,
      dolarAnterior: dolarAnterior ?? this.dolarAnterior,
      ultimoDolarConsultado:
          ultimoDolarConsultado ?? this.ultimoDolarConsultado,
      products: products ?? this.products,
    );
  }

  Map<String, dynamic> toJson() => {
    'businessName': businessName,
    'subtitle': subtitle,
    'accentColorValue': accentColorValue,
    'roundToThousands': roundToThousands,
    'dolarAnterior': dolarAnterior,
    'ultimoDolarConsultado': ultimoDolarConsultado,
    'products': products.map((p) => p.toJson()).toList(),
  };

  factory CatalogData.fromJson(Map<String, dynamic> json) => CatalogData(
    businessName: json['businessName'] as String? ?? 'Mi Negocio',
    subtitle: json['subtitle'] as String? ?? '',
    accentColorValue: json['accentColorValue'] as int? ?? 0xFF1F6F5B,
    roundToThousands: json['roundToThousands'] as bool? ?? false,
    dolarAnterior: (json['dolarAnterior'] as num?)?.toDouble(),
    ultimoDolarConsultado: (json['ultimoDolarConsultado'] as num?)?.toDouble(),
    products: (json['products'] as List<dynamic>? ?? [])
        .map((e) => Product.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

const int productsPerPage = 6;

List<List<Product>> splitIntoPages(List<Product> products, int perPage) {
  final pages = <List<Product>>[];
  for (var i = 0; i < products.length; i += perPage) {
    final end = (i + perPage < products.length) ? i + perPage : products.length;
    pages.add(products.sublist(i, end));
  }
  return pages;
}

/// Arma las láminas del catálogo final omitiendo los productos sin stock.
List<List<Product>> buildCatalogPages(List<Product> products, int perPage) {
  return splitIntoPages(products.where((p) => !p.sinStock).toList(), perPage);
}

/// Estado del catálogo. Los productos y precios se guardan localmente en el móvil.
class CatalogStore extends ChangeNotifier {
  CatalogData data = const CatalogData(
    businessName: 'Mi Negocio',
    subtitle: 'Pedidos por WhatsApp',
    accentColorValue: 0xFF1F6F5B,
    products: [],
  );

  String filesDir = '';
  String cacheDir = '';
  bool loaded = false;

  bool dolarCargando = false;
  String? dolarError;
  String? dolarFechaTexto;
  DateTime? _ultimaConsultaDolar;

  /// Evita sobrescribir los datos guardados si falló la lectura inicial local.
  bool persistenceBlocked = false;

  Future<void> init() async {
    try {
      final local = await readLocalCatalog();
      filesDir = local.filesDir;
      cacheDir = local.cacheDir;
      final text = local.jsonText;
      if (text != null && text.isNotEmpty) {
        data = CatalogData.fromJson(jsonDecode(text) as Map<String, dynamic>);
      }
    } catch (_) {
      // Si falla la lectura local se inicia vacío, pero bloqueando escritura
      // para no pisar accidentalmente datos que ya estén guardados.
      persistenceBlocked = true;
    }
    loaded = true;
    notifyListeners();
    // Consulta automática de dólar cada vez que se abre la app.
    refreshDolar();
  }

  Future<void> _persist() async {
    if (persistenceBlocked) return;
    await persistCatalogJson(filesDir, jsonEncode(data.toJson()));
    notifyListeners();
  }

  /// Obtiene la cotización blue (venta). Si es la primera vez que se obtiene,
  /// fija el dólar de referencia inicial sin tocar los precios existentes.
  Future<void> refreshDolar({bool force = false}) async {
    if (dolarCargando) return;
    if (!force &&
        _ultimaConsultaDolar != null &&
        DateTime.now().difference(_ultimaConsultaDolar!) <
            const Duration(seconds: 30)) {
      return;
    }

    dolarCargando = true;
    dolarError = null;
    notifyListeners();

    try {
      final info = await DolarService.fetchBlueVenta();
      _ultimaConsultaDolar = DateTime.now();
      dolarFechaTexto = info.fechaActualizacion != null
          ? _formatFecha(info.fechaActualizacion!)
          : null;

      final nuevaReferencia = data.dolarAnterior ?? info.venta;
      data = data.copyWith(
        dolarAnterior: nuevaReferencia,
        ultimoDolarConsultado: info.venta,
      );
      debugPrint('Dólar blue venta obtenido: ${info.venta}');
      await _persist();
    } catch (e) {
      dolarError = 'No se pudo consultar el dólar (revisá tu conexión)';
      debugPrint('Error consultando dólar: $e');
      notifyListeners();
    } finally {
      dolarCargando = false;
      notifyListeners();
    }
  }

  static String _formatFecha(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m $h:$min';
  }

  /// Porcentaje de variación del dólar actual respecto al dólar anterior guardado.
  double? get variacionDolarPorcentaje {
    final actual = data.ultimoDolarConsultado;
    final anterior = data.dolarAnterior;
    if (actual == null || anterior == null || anterior == 0) return null;
    return ((actual - anterior) / anterior) * 100;
  }

  /// Multiplica todos los precios por (dólar actual / dólar anterior) y
  /// guarda el nuevo dólar como referencia para la próxima comparación.
  Future<double?> applyDolarUpdate() async {
    final actual = data.ultimoDolarConsultado;
    final anterior = data.dolarAnterior;
    if (actual == null || anterior == null || anterior <= 0) return null;
    final factor = actual / anterior;
    final updatedProducts = data.products
        .map((p) => p.copyWith(price: (p.price * factor).roundToDouble()))
        .toList();
    data = data.copyWith(products: updatedProducts, dolarAnterior: actual);
    await _persist();
    return (factor - 1) * 100;
  }

  Future<void> setRoundToThousands(bool value) {
    data = data.copyWith(roundToThousands: value);
    return _persist();
  }

  Future<void> updateInfo({
    required String businessName,
    required String subtitle,
    required int accentColorValue,
  }) {
    data = data.copyWith(
      businessName: businessName,
      subtitle: subtitle,
      accentColorValue: accentColorValue,
    );
    return _persist();
  }

  Future<void> addProduct(Product product) {
    data = data.copyWith(products: [...data.products, product]);
    return _persist();
  }

  Future<void> updateProduct(Product updated) {
    data = data.copyWith(
      products: data.products
          .map((p) => p.id == updated.id ? updated : p)
          .toList(),
    );
    return _persist();
  }

  Future<void> toggleSinStock(String id) {
    data = data.copyWith(
      products: data.products
          .map((p) => p.id == id ? p.copyWith(sinStock: !p.sinStock) : p)
          .toList(),
    );
    return _persist();
  }

  Future<void> deleteProduct(String id) async {
    Product? removed;
    for (final p in data.products) {
      if (p.id == id) removed = p;
    }
    data = data.copyWith(
      products: data.products.where((p) => p.id != id).toList(),
    );
    final imagePath = removed?.imagePath;
    if (imagePath != null) {
      await deleteCatalogImage(imagePath);
    }
    await _persist();
  }

  /// newIndex ya viene ajustado por onReorderItem tras quitar el elemento.
  Future<void> reorderProduct(int oldIndex, int newIndex) {
    final list = [...data.products];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    data = data.copyWith(products: list);
    return _persist();
  }

  /// Guarda las páginas ya exportadas en PNG dentro de la caché privada.
  Future<List<String>> writeExportedPages(List<List<int>> bytesByPage) {
    return writeExportedPngs(bytesByPage, cacheDir);
  }
}
