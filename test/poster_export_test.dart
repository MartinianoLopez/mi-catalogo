import 'dart:io';
import 'dart:ui' as ui;

import 'package:catalogo_local/catalog_store.dart';
import 'package:catalogo_local/main.dart';
import 'package:catalogo_local/poster.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('La lámina exporta un PNG válido de exactamente 1080x1920', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    final products = List.generate(
      6,
      (i) => Product(
        id: '$i',
        name: 'Producto de prueba número $i con nombre largo',
        price: (i + 1) * 1500.0,
        detail: 'Talla única · Varios colores',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: CatalogPoster(
              businessName: 'Boutique Ana',
              subtitle: 'Pedidos: 11 5555-5555 · Envíos nacionales',
              accent: const Color(0xFF1F6F5B),
              products: products,
              pageNumber: 1,
              pageCount: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: exportPixelRatio);
      expect(image.width, 1080);
      expect(image.height, 1920);

      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      expect(byteData, isNotNull);
      final bytes = byteData!.buffer.asUint8List();
      // Firma PNG: 137 80 78 71
      expect(bytes.sublist(0, 4), [137, 80, 78, 71]);
    });
  });

  testWidgets('Interfaz principal abre en tamaño de móvil sin desbordes', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('catalogo_test');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    const channel = MethodChannel('catalogo_nativo');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'getDirectories') {
        return {'filesDir': tempDir.path, 'cacheDir': tempDir.path};
      }
      return null;
    });
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const CatalogApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Catálogo y exportar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Catálogo omite productos sin stock y aplica redondeo a miles en la lámina',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync(
        'catalog_filter_test',
      );
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final store = CatalogStore();
      store.filesDir = tempDir.path;
      store.data = const CatalogData(
        businessName: 'Demo',
        subtitle: 'Pedidos',
        accentColorValue: 0xFF1F6F5B,
        roundToThousands: true,
        products: [
          Product(id: '1', name: 'ProductoConStock', price: 12500),
          Product(
            id: '2',
            name: 'ProductoAgotado',
            price: 24900,
            sinStock: true,
          ),
        ],
      );

      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(home: HomeShell(store: store)));
      await tester.pump();

      // En la lista de productos sí aparece marcado como SIN STOCK.
      expect(find.textContaining('SIN STOCK'), findsOneWidget);

      // En la pestaña Catálogo se omite por completo.
      await tester.tap(find.text('Catálogo y exportar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.text('ProductoAgotado'), findsNothing);
      expect(find.text('SIN STOCK'), findsNothing);
      expect(find.text('ProductoConStock'), findsOneWidget);
      expect(find.text(r'$13.000'), findsOneWidget);
      expect(find.text(r'$12.500'), findsNothing);
    },
  );

  testWidgets(
    'Lista de productos con tarjeta de dólar y botón sin stock no desborda en móvil',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('home_ui_test');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final store = CatalogStore();
      store.filesDir = tempDir.path;
      store.data = CatalogData(
        businessName: 'Catálogo Demo',
        subtitle: 'Pedidos por WhatsApp',
        accentColorValue: 0xFF1F6F5B,
        dolarAnterior: 1700,
        ultimoDolarConsultado: 1715,
        products: [
          const Product(id: '1', name: 'Remera de algodón', price: 15000),
          const Product(
            id: '2',
            name: 'Buzo con capucha',
            price: 28500,
            sinStock: true,
          ),
        ],
      );

      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(home: HomeShell(store: store)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.text('Dólar blue (venta)'), findsOneWidget);
      expect(find.textContaining('Dólar anterior:'), findsOneWidget);
      expect(find.text('Actualizar precios según el dólar'), findsOneWidget);

      // Probar botón de marcar sin stock sobre el primer producto.
      await tester.tap(find.byTooltip('Marcar sin stock').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(store.data.products.first.sinStock, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
