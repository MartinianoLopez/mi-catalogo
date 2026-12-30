import 'dart:convert';
import 'dart:io';

import 'package:catalogo_local/catalog_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('splitIntoPages', () {
    Product makeProduct(int i) =>
        Product(id: '$i', name: 'P$i', price: i * 100.0);

    test('agrupa de a 6 productos por lámina conservando el orden', () {
      final products = List.generate(14, makeProduct);
      final pages = splitIntoPages(products, 6);

      expect(pages.length, 3);
      expect(pages[0].length, 6);
      expect(pages[1].length, 6);
      expect(pages[2].length, 2);
      expect(pages[2].first.name, 'P12');
    });

    test('devuelve lista vacía cuando no hay productos', () {
      expect(splitIntoPages([], 6), isEmpty);
    });
  });

  group('pesos argentinos', () {
    test(
      'parseArsPrice interpreta formato argentino y acepta teclado numérico',
      () {
        expect(parseArsPrice('12500'), 12500);
        expect(parseArsPrice('12.500'), 12500);
        expect(parseArsPrice('12.500,50'), 12500.5);
        expect(parseArsPrice('12500.50'), 12500.5);
        expect(parseArsPrice(r'$ 12.500'), 12500);
        expect(parseArsPrice('1.000.000'), 1000000);
        expect(parseArsPrice(''), isNull);
        expect(parseArsPrice('abc'), isNull);
        expect(parseArsPrice('-500'), isNull);
      },
    );

    test('formatArs muestra siempre \$ y separador de miles argentino', () {
      expect(formatArs(0), r'$0');
      expect(formatArs(12500), r'$12.500');
      expect(formatArs(1250.5), r'$1.250,50');
      expect(formatArs(1000000), r'$1.000.000');
    });
  });

  test('CatalogData se serializa y deserializa en JSON sin perder datos', () {
    const original = CatalogData(
      businessName: 'Boutique Ana',
      subtitle: 'Pedidos: 11 5555-5555',
      accentColorValue: 0xFFC0563B,
      products: [
        Product(
          id: 'a1',
          name: 'Blusa',
          price: 12500,
          detail: 'Talla M',
          imagePath: '/data/foto_1.jpg',
        ),
      ],
    );

    final restored = CatalogData.fromJson(original.toJson());

    expect(restored.businessName, original.businessName);
    expect(restored.subtitle, original.subtitle);
    expect(restored.accentColorValue, original.accentColorValue);
    expect(restored.products.length, 1);
    expect(restored.products.first.price, 12500);
    expect(restored.products.first.imagePath, '/data/foto_1.jpg');
    expect(restored.products.first.detail, 'Talla M');
  });

  group('stock, redondeo y dólar', () {
    test('roundArsThousands redondea al múltiplo de 1000 más cercano', () {
      expect(roundArsThousands(12500), 13000);
      expect(roundArsThousands(12499), 12000);
      expect(roundArsThousands(15400), 15000);
      expect(roundArsThousands(15000), 15000);
      expect(roundArsThousands(0), 0);
    });

    test('JSON viejo sin campos nuevos carga con valores por defecto', () {
      final restored = CatalogData.fromJson({
        'businessName': 'Catálogo Demo',
        'subtitle': 'Pedidos por WhatsApp',
        'accentColorValue': 0xFF1F6F5B,
        'products': [
          {'id': 'demo_1', 'name': 'Remera', 'price': 15000},
        ],
      });

      expect(restored.roundToThousands, isFalse);
      expect(restored.dolarAnterior, isNull);
      expect(restored.ultimoDolarConsultado, isNull);
      expect(restored.products.single.sinStock, isFalse);
    });

    test('sinStock y datos del dólar se conservan en JSON', () {
      const original = CatalogData(
        businessName: 'Demo',
        subtitle: '',
        accentColorValue: 0xFF1F6F5B,
        roundToThousands: true,
        dolarAnterior: 1700,
        ultimoDolarConsultado: 1715,
        products: [
          Product(id: '1', name: 'Mate', price: 16500, sinStock: true),
        ],
      );

      final restored = CatalogData.fromJson(original.toJson());
      expect(restored.roundToThousands, isTrue);
      expect(restored.dolarAnterior, 1700);
      expect(restored.ultimoDolarConsultado, 1715);
      expect(restored.products.single.sinStock, isTrue);
    });

    test('applyDolarUpdate multiplica precios por el factor y guarda el nuevo dólar anterior', () async {
      final tmp = Directory.systemTemp.createTempSync('dolar_store_test');
      addTearDown(() => tmp.deleteSync(recursive: true));

      final store = CatalogStore();
      store.filesDir = tmp.path;
      await store.updateInfo(
        businessName: 'Demo',
        subtitle: '',
        accentColorValue: 0xFF1F6F5B,
      );
      await store.addProduct(const Product(id: '1', name: 'A', price: 10000));
      await store.addProduct(
        const Product(id: '2', name: 'B', price: 15000, sinStock: true),
      );

      // Simula primera consulta guardada y nueva cotización consultada.
      final withPrev = store.data.copyWith(
        dolarAnterior: 1700,
        ultimoDolarConsultado: 1870, // +10 %
      );
      store.data = withPrev;

      expect(store.variacionDolarPorcentaje, closeTo(10, 0.0001));
      final pct = await store.applyDolarUpdate();

      expect(pct, closeTo(10, 0.0001));
      expect(store.data.products[0].price, 11000);
      expect(store.data.products[1].price, 16500);
      expect(store.data.products[1].sinStock, isTrue);
      expect(store.data.dolarAnterior, 1870);
      expect(store.variacionDolarPorcentaje, 0);

      // Verifica persistencia en disco.
      final reloaded = CatalogStore();
      reloaded.filesDir = tmp.path;
      reloaded.data = CatalogData.fromJson(
        await File('${tmp.path}/catalogo/datos.json').readAsString().then(
          (s) =>
              Map<String, dynamic>.from(const JsonDecoder().convert(s) as Map),
        ),
      );
      expect(reloaded.data.dolarAnterior, 1870);
      expect(reloaded.data.products[0].price, 11000);
    });

    test('buildCatalogPages omite sin stock y compacta las láminas', () {
      final products = List.generate(8, (i) {
        return Product(
          id: '$i',
          name: 'Prod $i',
          price: 1000,
          sinStock: i == 1 || i == 5,
        );
      });

      final pages = buildCatalogPages(products, 6);
      expect(pages.length, 1);
      expect(pages.single.length, 6);
      expect(pages.single.any((p) => p.sinStock), isFalse);
      expect(pages.single.map((p) => p.id).toList(), [
        '0',
        '2',
        '3',
        '4',
        '6',
        '7',
      ]);

      // Si todos están sin stock no se genera ninguna lámina.
      final allOut = products.map((p) => p.copyWith(sinStock: true)).toList();
      expect(buildCatalogPages(allOut, 6), isEmpty);
    });

    test('toggleSinStock alterna el estado sin tocar el precio', () async {
      final tmp = Directory.systemTemp.createTempSync('stock_store_test');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final store = CatalogStore();
      store.filesDir = tmp.path;
      await store.addProduct(
        const Product(id: 'x', name: 'Gorra', price: 9500),
      );

      await store.toggleSinStock('x');
      expect(store.data.products.single.sinStock, isTrue);
      expect(store.data.products.single.price, 9500);

      await store.toggleSinStock('x');
      expect(store.data.products.single.sinStock, isFalse);
    });
  });
}
