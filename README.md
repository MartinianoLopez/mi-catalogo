# Mi Catálogo

App de catálogo de productos (Android y PWA web) pensada para compartir imágenes de **1080 × 1920 px** listas para WhatsApp, con precios siempre en pesos argentinos (`$12.500`) y datos guardados **100 % en el dispositivo del usuario**.

PWA publicada en GitHub Pages: **https://martinianolopez.github.io/mi-catalogo/**

## Funciones principales

- Productos con foto, nombre, precio en pesos argentinos, detalle corto y orden personalizado.
- Botón «Sin stock»: los productos marcados sin stock **no aparecen** en la vista previa ni en las imágenes exportadas, y los demás se reacomodan de a 6 por lámina.
- Láminas verticales de **1080 × 1920 px** listas para estados/chats de WhatsApp.
- Switch «Redondear precios a los miles»: afecta **solo** lo que se muestra en la lámina final (los precios guardados no se modifican).
- Cotización del dólar blue (venta) consultada a `https://dolarapi.com/v1/dolares` al abrir, al volver a la app o al tocar actualizar. Con botón para actualizar precios según la variación porcentual respecto del dólar anterior de referencia.
- Compartir / guardar:
  - **Android**: comparte por WhatsApp u otra app nativa, o guarda en Galería › `Pictures/Catálogo`.
  - **PWA (iPhone / iOS)**: abre la hoja nativa de compartir de Apple con los PNG adjuntos (Web Share API con archivos) para enviarlos por WhatsApp o «Guardar en Fotos». Si el navegador no permite abrir esa hoja en ese instante, ofrece un botón directo para reintentar con el toque del usuario y, como respaldo, descarga los PNG (`Archivos › Descargas`).
- Privacidad: **ningún dato del catálogo se sube a servidores**. En Android se guarda en archivos privados de la app; en web/PWA se guarda en **IndexedDB** del navegador del dispositivo (fotos comprimidas a JPEG de hasta 1000 px en data URL) y se solicita almacenamiento persistente. La única llamada a internet de la app es la cotización del dólar (Roboto, fuente de símbolos y CanvasKit van incluidos localmente).

## Instalar la PWA en iPhone

1. Abrí `https://martinianolopez.github.io/mi-catalogo/` en **Safari**.
2. Tocá el botón **Compartir** (cuadrado con flecha hacia arriba).
3. Elegí **Agregar a pantalla de inicio** y luego **Agregar**.
4. Desde entonces se abre con el ícono «Mi Catálogo» a pantalla completa (`standalone`), como app instalada, sin caducidad y sin necesidad de App Store ni cuenta Apple paga.

> Nota: al ser una PWA, los datos viven en el almacenamiento web de iOS asociado a ese sitio. Si se elimina el ícono de inicio junto con los datos del sitio web, o se borran los datos del sitio en Ajustes de Safari, el catálogo local de ese teléfono se borra. Los datos de un dispositivo no se sincronizan automáticamente con otro.

## Ejecutar con F5 desde VS Code

Requisitos: Flutter SDK estable (desarrollado y verificado con Flutter 3.50.4 / Dart 3.14.4) y, para Android, Android SDK / JDK 17.

En `.vscode/launch.json` hay dos configuraciones listas para **F5**:

- **Mi Catálogo (Android)**: ejecuta en el dispositivo Android conectado o emulador seleccionado.
- **Mi Catálogo (PWA en Chromium)**: ejecuta en web usando `/usr/bin/chromium` como navegador (`CHROME_EXECUTABLE`).

Desde terminal:

```bash
flutter pub get
flutter run -d chrome          # web local (definir CHROME_EXECUTABLE si hace falta)
flutter build apk --release    # APK Android en build/app/outputs/flutter-apk/
flutter build web --release --base-href /mi-catalogo/
```

## Tests

```bash
flutter analyze
flutter test --timeout=60s
```

Los tests unitarios y de widgets cubren formato ARS, parseo de precios, división en páginas de a 6, omisión de `sinStock`, redondeo a miles en lámina y exportación real de PNG de **1080 × 1920**.

> **Importante sobre `integration_test/catalog_flow_test.dart`**: está pensado solo para pruebas de desarrollo en un dispositivo de prueba Android, porque desinstala la app antes de correr y eso borra los datos guardados. No ejecutarlo en un teléfono con productos reales.

## Publicación en GitHub Pages

- Rama `main`: código fuente del proyecto (Flutter multiplataforma: Android + Web/PWA).
- Rama `gh-pages`: contenido compilado de `build/web` (`flutter build web --release --base-href /mi-catalogo/`) más un archivo vacío `.nojekyll` para que GitHub Pages no procese con Jekyll.
- El service worker propio (`web/sw.js`) cachea el shell completo de la app para apertura sin conexión, sirve CanvasKit desde el mismo dominio y deja las consultas al dólar salir directo a internet sin cachear.

## Licencias de terceros

- Tipografía **Roboto**: Apache License 2.0 (`assets/fonts/Roboto.woff2`).
- Fuente de símbolos **Noto Sans Symbols**: SIL Open Font License 1.1 (`web/fonts_fallback/`).
- Motor gráfico **CanvasKit / Skia** (incluido en el build web de Flutter): BSD License.
