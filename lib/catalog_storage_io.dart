import 'dart:io';

import 'native_bridge.dart';

typedef LocalCatalogLoad = ({
  String filesDir,
  String cacheDir,
  String? jsonText,
});

Future<LocalCatalogLoad> readLocalCatalog() async {
  final dirs = await NativeBridge.getDirectories();
  final filesDir = dirs['filesDir'] ?? '';
  final cacheDir = dirs['cacheDir'] ?? '';
  final file = File('$filesDir/catalogo/datos.json');
  String? jsonText;
  if (filesDir.isNotEmpty && await file.exists()) {
    jsonText = await file.readAsString();
  }
  return (filesDir: filesDir, cacheDir: cacheDir, jsonText: jsonText);
}

Future<void> persistCatalogJson(String filesDir, String json) async {
  if (filesDir.isEmpty) return;
  final file = File('$filesDir/catalogo/datos.json');
  await file.parent.create(recursive: true);
  await file.writeAsString(json);
}

Future<void> deleteCatalogImage(String imagePath) async {
  final imageFile = File(imagePath);
  if (imageFile.existsSync()) imageFile.deleteSync();
}

Future<List<String>> writeExportedPngs(
  List<List<int>> bytesByPage,
  String cacheDir,
) async {
  final dir = Directory('$cacheDir/export');
  if (await dir.exists()) {
    await dir.delete(recursive: true);
  }
  await dir.create(recursive: true);
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final paths = <String>[];
  for (var i = 0; i < bytesByPage.length; i++) {
    final path = '${dir.path}/catalogo_${stamp}_${i + 1}.png';
    await File(path).writeAsBytes(bytesByPage[i]);
    paths.add(path);
  }
  return paths;
}
