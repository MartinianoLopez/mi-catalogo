import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog_store.dart';
import 'editors.dart';
import 'poster.dart';
import 'product_image.dart';
import 'web_delivery.dart';

void main() {
  runApp(const CatalogApp());
}

class CatalogApp extends StatefulWidget {
  const CatalogApp({super.key});

  @override
  State<CatalogApp> createState() => _CatalogAppState();
}

class _CatalogAppState extends State<CatalogApp> {
  final CatalogStore store = CatalogStore();

  @override
  void initState() {
    super.initState();
    store.init();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mi Catálogo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F6F5B)),
        scaffoldBackgroundColor: const Color(0xFFFAF9F6),
      ),
      home: HomeShell(store: store),
    );
  }
}

class HomeShell extends StatefulWidget {
  final CatalogStore store;

  const HomeShell({super.key, required this.store});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  int _previewPage = 0;
  final PageController _pageController = PageController();

  final GlobalKey _captureKey = GlobalKey();
  bool _exporting = false;
  int _exportTotal = 1;
  int _capturePageIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      store.refreshDolar();
    }
  }

  CatalogStore get store => widget.store;

  static String _formatPorcentaje(double value) {
    final sign = value > 0.005
        ? '+'
        : value < -0.005
        ? ''
        : '';
    return '$sign${value.toStringAsFixed(2).replaceAll('.', ',')} %';
  }

  Future<void> _confirmApplyDolar() async {
    final actual = store.data.ultimoDolarConsultado;
    final anterior = store.data.dolarAnterior;
    final variacion = store.variacionDolarPorcentaje;
    if (actual == null || anterior == null || variacion == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Actualizar precios por dólar'),
        content: Text(
          'Dólar blue anterior: ${formatArs(anterior)}\n'
          'Dólar blue actual: ${formatArs(actual)}\n'
          'Variación: ${_formatPorcentaje(variacion)}\n\n'
          'Se multiplicarán los precios de los ${store.data.products.length} productos '
          'por esa variación y se guardará $formatArs(actual) como nuevo dólar anterior.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final pct = await store.applyDolarUpdate();
    if (!mounted || pct == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Precios actualizados (${_formatPorcentaje(pct)}). Nuevo dólar guardado.',
        ),
      ),
    );
  }

  Future<void> _openProductEditor({Product? existing}) async {
    final result = await showProductEditor(context, existing: existing);
    if (result == null) return;
    if (existing == null) {
      await store.addProduct(result);
    } else {
      await store.updateProduct(result);
    }
  }

  Future<void> _confirmDelete(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text('¿Quitar "${product.name}" del catálogo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await store.deleteProduct(product.id);
    }
  }

  Future<List<Uint8List>> _capturePages(List<List<Product>> pages) async {
    final imagePaths = pages
        .expand((page) => page)
        .map((p) => p.imagePath)
        .whereType<String>()
        .where((path) => path.isNotEmpty)
        .toSet();

    for (final path in imagePaths) {
      final provider = productImageProvider(path);
      if (provider == null) continue;
      try {
        await precacheImage(provider, context);
      } catch (_) {
        // Si una foto ya no existe se mostrará el marcador de posición.
      }
    }

    setState(() {
      _exporting = true;
      _exportTotal = pages.length;
      _capturePageIndex = 0;
    });

    final result = <Uint8List>[];
    try {
      for (var i = 0; i < pages.length; i++) {
        setState(() => _capturePageIndex = i);
        await WidgetsBinding.instance.endOfFrame;
        await WidgetsBinding.instance.endOfFrame;

        final boundary =
            _captureKey.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
        if (boundary == null) {
          throw StateError('No se pudo preparar la lámina para exportar');
        }
        final image = await boundary.toImage(pixelRatio: exportPixelRatio);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (data == null) throw StateError('No se pudo codificar la imagen');
        result.add(data.buffer.asUint8List());
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
    return result;
  }

  Future<void> _exportAndShare({required bool whatsapp}) async {
    if (_exporting) return;
    final pages = buildCatalogPages(store.data.products, productsPerPage);
    if (pages.isEmpty) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _capturePages(pages);
      if (kIsWeb) {
        final result = await shareWebPngs(bytes, whatsapp: whatsapp);
        await _handleWebDelivery(bytes, whatsapp: whatsapp, initial: result);
        return;
      }
      final paths = await store.writeExportedPages(bytes);
      await NativeBridge.shareImages(paths, whatsapp: whatsapp);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo compartir: $e')),
      );
    }
  }

  Future<void> _exportAndSave() async {
    if (_exporting) return;
    final pages = buildCatalogPages(store.data.products, productsPerPage);
    if (pages.isEmpty) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _capturePages(pages);
      if (kIsWeb) {
        // En iPhone el menú nativo incluye «Guardar en Fotos»; si no está
        // disponible se descargan los PNG directamente.
        final result = await shareWebPngs(bytes, whatsapp: false);
        await _handleWebDelivery(bytes, whatsapp: false, initial: result);
        return;
      }
      final paths = await store.writeExportedPages(bytes);
      final saved = await NativeBridge.saveToGallery(paths);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Guardadas $saved imágenes en Galería › Pictures/Catálogo',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  Future<void> _handleWebDelivery(
    List<Uint8List> bytes, {
    required bool whatsapp,
    required DeliveryResult initial,
  }) async {
    var result = initial;
    if (result.status == DeliveryStatus.gestureRequired) {
      final chosen = await showDialog<DeliveryResult>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Imágenes listas'),
          content: const Text(
            'Tocá «Compartir / Guardar» para abrir el menú del teléfono (WhatsApp o «Guardar en Fotos»), o descargá los PNG.',
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final count = await downloadWebPngs(bytes);
                if (ctx.mounted) {
                  Navigator.of(ctx)
                      .pop(DeliveryResult(DeliveryStatus.downloaded, count));
                }
              },
              child: const Text('Descargar PNG'),
            ),
            FilledButton(
              onPressed: () async {
                // Se invoca directamente en el onPressed para conservar el gesto.
                final res = await shareWebPngs(bytes, whatsapp: whatsapp);
                if (ctx.mounted) Navigator.of(ctx).pop(res);
              },
              child: const Text('Compartir / Guardar'),
            ),
          ],
        ),
      );
      if (chosen != null) result = chosen;
      if (result.status == DeliveryStatus.gestureRequired) {
        final count = await downloadWebPngs(bytes);
        result = DeliveryResult(DeliveryStatus.downloaded, count);
      }
    }
    if (!mounted) return;
    if (result.status == DeliveryStatus.downloaded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(
            'Se descargaron ${result.count} imágenes PNG. En iPhone abrí Archivos › Descargas para enviarlas por WhatsApp o guardarlas en Fotos.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final data = store.data;
        final pages = buildCatalogPages(data.products, productsPerPage);

        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: Text(
                  _tabIndex == 0 ? 'Mi Catálogo' : 'Tu catálogo en imágenes',
                ),
                centerTitle: false,
              ),
              body: IndexedStack(
                index: _tabIndex,
                children: [
                  _buildProductsTab(data),
                  _buildCatalogTab(data, pages),
                ],
              ),
              floatingActionButton: _tabIndex == 0
                  ? FloatingActionButton.extended(
                      onPressed: () => _openProductEditor(),
                      icon: const Icon(Icons.add),
                      label: const Text('Agregar'),
                    )
                  : null,
              bottomNavigationBar: NavigationBar(
                selectedIndex: _tabIndex,
                onDestinationSelected: (index) =>
                    setState(() => _tabIndex = index),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.inventory_2_outlined),
                    selectedIcon: Icon(Icons.inventory_2),
                    label: 'Productos',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.image_outlined),
                    selectedIcon: Icon(Icons.image),
                    label: 'Catálogo y exportar',
                  ),
                ],
              ),
            ),
            if (_exporting) _buildExportOverlay(pages),
          ],
        );
      },
    );
  }

  Widget _buildProductsTab(CatalogData data) {
    final products = data.products;
    final sinStockCount = products.where((p) => p.sinStock).length;
    final pageCount = buildCatalogPages(products, productsPerPage).length;

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          elevation: 0,
          color: Theme.of(context).colorScheme.surfaceContainerHighest
              .withValues(alpha: 0.45),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => showCatalogInfoEditor(context, store),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: data.accentColor,
                    foregroundColor: const Color(0xFFFFFFFF),
                    child: const Icon(Icons.storefront),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.businessName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (data.subtitle.isNotEmpty)
                          Text(
                            data.subtitle,
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => showCatalogInfoEditor(context, store),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                ],
              ),
            ),
          ),
        ),
        _buildDolarCard(data),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              products.isEmpty
                  ? '0 productos'
                  : '${products.length} productos${sinStockCount > 0 ? ' · $sinStockCount sin stock' : ''} · $pageCount ${pageCount == 1 ? "imagen" : "imágenes"} con stock',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
        Expanded(
          child: products.isEmpty
              ? LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 60,
                                color: Theme.of(context).colorScheme.outline,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Arma tu catálogo',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Agrega la foto, nombre y precio de cada producto. Luego expórtalo como imágenes listas para WhatsApp.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: () => _openProductEditor(),
                                icon: const Icon(Icons.add),
                                label: const Text('Agregar primer producto'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: products.length,
                  onReorderItem: (oldIndex, newIndex) {
                    store.reorderProduct(oldIndex, newIndex);
                  },
                  itemBuilder: (context, index) {
                    final p = products[index];
                    final imageProvider = productImageProvider(p.imagePath);
                    return Card(
                      key: ValueKey(p.id),
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: Theme.of(context).dividerColor),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        onTap: () => _openProductEditor(existing: p),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 52,
                            height: 52,
                            color: const Color(0xFFEFEDE8),
                            child: imageProvider != null
                                ? Image(
                                    image: ResizeImage.resizeIfNeeded(
                                      200,
                                      null,
                                      imageProvider,
                                    ),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.image_outlined,
                                      color: Color(0xFF999999),
                                    ),
                                  )
                                : const Icon(
                                    Icons.image_outlined,
                                    color: Color(0xFF999999),
                                  ),
                          ),
                        ),
                        title: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: p.sinStock
                                ? Theme.of(context).disabledColor
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (p.sinStock) 'SIN STOCK',
                            formatArs(p.price),
                            if (p.detail.isNotEmpty) p.detail,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.sinStock ? const Color(0xFFC62828) : null,
                            fontWeight: p.sinStock
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: p.sinStock
                                  ? 'Marcar con stock'
                                  : 'Marcar sin stock',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                p.sinStock
                                    ? Icons.check_circle
                                    : Icons.do_not_disturb_on_outlined,
                                color: p.sinStock
                                    ? const Color(0xFF1FA855)
                                    : Theme.of(context).colorScheme.outline,
                              ),
                              onPressed: () => store.toggleSinStock(p.id),
                            ),
                            IconButton(
                              tooltip: 'Eliminar',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _confirmDelete(p),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(Icons.drag_handle),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildDolarCard(CatalogData data) {
    final actual = data.ultimoDolarConsultado;
    final anterior = data.dolarAnterior;
    final variacion = store.variacionDolarPorcentaje;
    final puedeActualizar =
        variacion != null &&
        variacion.abs() >= 0.005 &&
        !store.dolarCargando &&
        data.products.isNotEmpty;

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      elevation: 0,
      color: Theme.of(context).colorScheme.primaryContainer
          .withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Dólar blue (venta)',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (store.dolarCargando)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  IconButton(
                    tooltip: 'Consultar cotización ahora',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: () => store.refreshDolar(force: true),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        actual != null ? formatArs(actual) : 'Consultando...',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        anterior != null
                            ? 'Dólar anterior: ${formatArs(anterior)}'
                            : 'Sin dólar anterior guardado',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (variacion != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: variacion.abs() < 0.005
                          ? Colors.black12
                          : variacion > 0
                          ? const Color(0x1A1FA855)
                          : const Color(0x1AC62828),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _formatPorcentaje(variacion),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: variacion.abs() < 0.005
                            ? Theme.of(context).colorScheme.outline
                            : variacion > 0
                            ? const Color(0xFF157A3E)
                            : const Color(0xFFC62828),
                      ),
                    ),
                  ),
              ],
            ),
            if (store.dolarError != null || store.dolarFechaTexto != null) ...[
              const SizedBox(height: 4),
              Text(
                store.dolarError ?? 'Cotización al ${store.dolarFechaTexto}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: store.dolarError != null
                      ? const Color(0xFFC62828)
                      : null,
                ),
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: puedeActualizar ? _confirmApplyDolar : null,
                icon: const Icon(Icons.price_change_outlined, size: 18),
                label: Text(
                  variacion != null && variacion.abs() < 0.005
                      ? 'El dólar no varió respecto al anterior'
                      : 'Actualizar precios según el dólar',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatalogTab(CatalogData data, List<List<Product>> pages) {
    if (pages.isEmpty) {
      final allSinStock = data.products.isNotEmpty;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.image_outlined,
                size: 60,
                color: Color(0xFF999999),
              ),
              const SizedBox(height: 16),
              Text(
                allSinStock
                    ? 'No hay productos con stock'
                    : 'Primero agrega productos',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                allSinStock
                    ? 'Los productos sin stock no aparecen en la imagen final. Volvé a la pestaña Productos y marcá alguno con stock (ícono ✓).'
                    : 'Aquí verás cómo queda cada imagen de tu catálogo antes de enviarla.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _openProductEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Agregar producto'),
              ),
            ],
          ),
        ),
      );
    }

    if (_previewPage >= pages.length) {
      _previewPage = pages.length - 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(_previewPage);
        }
      });
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            '${pages.length} ${pages.length == 1 ? "imagen" : "imágenes"} PNG · 1080 × 1920 px',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          title: const Text('Redondear precios a los miles'),
          subtitle: Text(
            data.roundToThousands
                ? 'Activo en la imagen final (ej: \$12.500 → \$13.000). Tus precios guardados no cambian.'
                : 'Ej: \$12.500 se mostrará como \$13.000 en la imagen final.',
          ),
          value: data.roundToThousands,
          onChanged: (value) => store.setRoundToThousands(value),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: pages.length,
            onPageChanged: (index) => setState(() => _previewPage = index),
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 8),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: posterWidth / posterHeight,
                    child: Material(
                      elevation: 4,
                      shadowColor: Colors.black38,
                      borderRadius: BorderRadius.circular(10),
                      clipBehavior: Clip.antiAlias,
                      child: FittedBox(
                        child: CatalogPoster(
                          businessName: data.businessName,
                          subtitle: data.subtitle,
                          accent: data.accentColor,
                          products: pages[index],
                          pageNumber: index + 1,
                          pageCount: pages.length,
                          roundToThousands: data.roundToThousands,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (pages.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Lámina ${_previewPage + 1} de ${pages.length}   '),
                ...List.generate(
                  pages.length,
                  (index) => GestureDetector(
                    onTap: () {
                      _pageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                      );
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: index == _previewPage
                            ? data.accentColor
                            : Theme.of(context).dividerColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: () => _exportAndShare(whatsapp: true),
                    icon: const Icon(Icons.send),
                    label: const Text('Enviar por WhatsApp'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1FA855),
                      foregroundColor: const Color(0xFFFFFFFF),
                      minimumSize: const Size.fromHeight(50),
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exportAndSave,
                          icon: const Icon(Icons.save_alt, size: 18),
                          label: Text(kIsWeb ? 'Guardar en Fotos' : 'Galería'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _exportAndShare(whatsapp: false),
                          icon: const Icon(Icons.ios_share, size: 18),
                          label: const Text('Compartir con...'),
                        ),
                      ),
                    ],
                  ),
                  if (kIsWeb) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Se abre el menú nativo del teléfono: elegí WhatsApp o «Guardar en Fotos». Si tu navegador lo bloquea, los PNG se descargan.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExportOverlay(List<List<Product>> pages) {
    final data = store.data;
    final pageItems = pages[_capturePageIndex.clamp(0, pages.length - 1)];
    return Positioned.fill(
      child: Material(
        color: const Color(0xFFF6F4EF),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                    child: RepaintBoundary(
                      key: _captureKey,
                      child: CatalogPoster(
                        businessName: data.businessName,
                        subtitle: data.subtitle,
                        accent: data.accentColor,
                        products: pageItems,
                        pageNumber: _capturePageIndex + 1,
                        pageCount: pages.length,
                        roundToThousands: data.roundToThousands,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
                child: Column(
                  children: [
                    Text(
                      'Generando imágenes ${_capturePageIndex + 1} de $_exportTotal...',
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: (_capturePageIndex) / _exportTotal,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
