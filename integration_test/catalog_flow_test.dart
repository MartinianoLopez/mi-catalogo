import 'dart:io';
import 'dart:ui' as ui;

import 'package:catalogo_local/catalog_store.dart';
import 'package:catalogo_local/main.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('En Android real: guardar precios ARS, exportar PNG y guardar en Galería',
      (tester) async {
    final store = CatalogStore();
    await store.init();
    expect(store.filesDir, isNotEmpty);
    expect(store.cacheDir, isNotEmpty);

    // Carpeta temporal aislada para no tocar los datos reales del usuario.
    final realFilesDir = store.filesDir;
    final tmpDir = Directory('$realFilesDir/_integration_test_tmp');
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    store.filesDir = tmpDir.path;

    final testImagePath = '${store.filesDir}/catalogo/test_logo_color.png';
    await File(testImagePath).parent.create(recursive: true);
    try {
      // Generar una foto real de muestra en el dispositivo.
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 600, 600),
        Paint()..color = const Color(0xFF28A984),
      );
      canvas.drawCircle(
        const Offset(300, 300),
        150,
        Paint()..color = const Color(0xFFFFC145),
      );
      final picture = recorder.endRecording();
      final img = await picture.toImage(600, 600);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      await File(testImagePath).writeAsBytes(bytes!.buffer.asUint8List());

      for (var i = 0; i < 7; i++) {
        await store.addProduct(
          Product(
            id: 'test_$i',
            name: 'Producto prueba ${i + 1}',
            price: i == 0 ? 12500 : (12500 * (i + 1)).toDouble(),
            detail: 'Talla única',
            imagePath: i.isEven ? testImagePath : null,
          ),
        );
      }
      expect(store.data.products.length, 7);
      expect(splitIntoPages(store.data.products, productsPerPage).length, 2);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: HomeShell(store: store),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Verifica que la lista ya muestra pesos argentinos con separador de miles.
      expect(find.textContaining(r'$12.500'), findsWidgets);

      await tester.tap(find.text('Catálogo y exportar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Galería'));
      await tester.pump();

      var foundSnack = false;
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        if (find.textContaining('Guardadas 2 imágenes').evaluate().isNotEmpty) {
          foundSnack = true;
          break;
        }
      }
      expect(foundSnack, isTrue, reason: 'No apareció confirmación de guardado en Galería');
      expect(tester.takeException(), isNull);

      // Verificar dimensiones reales de los PNG generados por la GPU del móvil.
      final exportDir = Directory('${store.cacheDir}/export');
      final pngFiles = exportDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .toList();
      expect(pngFiles.length, 2);

      for (final f in pngFiles) {
        final raw = await f.readAsBytes();
        final codec = await ui.instantiateImageCodec(raw);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 1080);
        expect(frame.image.height, 1920);
        frame.image.dispose();
        codec.dispose();
      }
    } finally {
      store.filesDir = realFilesDir;
      if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    }
  });
}
