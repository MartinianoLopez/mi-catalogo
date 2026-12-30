import 'package:material_ui/material_ui.dart';

import 'catalog_store.dart';
import 'product_image.dart';

const List<Color> catalogAccentColors = [
  Color(0xFF1F6F5B),
  Color(0xFFC0563B),
  Color(0xFF1F3A5F),
  Color(0xFF6B3FA0),
  Color(0xFFC13B6A),
  Color(0xFF222222),
];

Future<void> showCatalogInfoEditor(BuildContext context, CatalogStore store) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CatalogInfoSheet(store: store),
  );
}

class _CatalogInfoSheet extends StatefulWidget {
  final CatalogStore store;

  const _CatalogInfoSheet({required this.store});

  @override
  State<_CatalogInfoSheet> createState() => _CatalogInfoSheetState();
}

class _CatalogInfoSheetState extends State<_CatalogInfoSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _subtitleController;
  late int _selectedColor;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.store.data.businessName,
    );
    _subtitleController = TextEditingController(
      text: widget.store.data.subtitle,
    );
    _selectedColor = widget.store.data.accentColorValue;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subtitleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await widget.store.updateInfo(
      businessName: _nameController.text.trim(),
      subtitle: _subtitleController.text.trim(),
      accentColorValue: _selectedColor,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Datos del catálogo',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre del negocio o título',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Escribe un nombre'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _subtitleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Contacto o mensaje (opcional)',
                  hintText: 'Ej: Pedidos: 300 123 4567 · Envíos nacionales',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Color principal',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: catalogAccentColors.map((color) {
                  final selected = color.toARGB32() == _selectedColor;
                  return GestureDetector(
                    onTap: () =>
                        setState(() => _selectedColor = color.toARGB32()),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? Colors.black87 : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 22,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<Product?> showProductEditor(BuildContext context, {Product? existing}) {
  return showModalBottomSheet<Product>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ProductEditorSheet(existing: existing),
  );
}

class _ProductEditorSheet extends StatefulWidget {
  final Product? existing;

  const _ProductEditorSheet({this.existing});

  @override
  State<_ProductEditorSheet> createState() => _ProductEditorSheetState();
}

class _ProductEditorSheetState extends State<_ProductEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _detailController;
  String? _imagePath;
  bool _pickingImage = false;
  bool _sinStock = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _nameController = TextEditingController(text: p?.name ?? '');
    _priceController = TextEditingController(
      text: p != null ? formatArsNumber(p.price) : '',
    );
    _detailController = TextEditingController(text: p?.detail ?? '');
    _imagePath = p?.imagePath;
    _sinStock = p?.sinStock ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_pickingImage) return;
    setState(() => _pickingImage = true);
    try {
      final path = await NativeBridge.pickImagePath();
      if (mounted && path != null) {
        setState(() => _imagePath = path);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo abrir la foto: $e')));
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      Product(
        id:
            widget.existing?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        name: _nameController.text.trim(),
        price: parseArsPrice(_priceController.text) ?? 0,
        detail: _detailController.text.trim(),
        imagePath: _imagePath,
        sinStock: _sinStock,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final imageProvider = productImageProvider(_imagePath);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'Nuevo producto' : 'Editar producto',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _pickPhoto,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 170,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1EFE9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD8D3C8)),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: imageProvider != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            Image(
                              image: imageProvider,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 40,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 8,
                              top: 8,
                              child: CircleAvatar(
                                backgroundColor: Colors.black54,
                                foregroundColor: Colors.white,
                                child: IconButton(
                                  tooltip: 'Quitar foto',
                                  icon: const Icon(Icons.close, size: 20),
                                  onPressed: () =>
                                      setState(() => _imagePath = null),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Center(
                          child: _pickingImage
                              ? const CircularProgressIndicator()
                              : const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.add_a_photo_outlined, size: 36),
                                    SizedBox(height: 8),
                                    Text('Tocar para elegir foto'),
                                  ],
                                ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre del producto',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Escribe el nombre'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Precio (pesos argentinos)',
                  hintText: 'Ej: 12.500',
                  prefixText: '\$ ',
                  helperText: 'Siempre se muestra en pesos argentinos (\$).',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => parseArsPrice(value ?? '') == null
                    ? 'Ingresa un precio válido'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _detailController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Detalle corto (opcional)',
                  hintText: 'Ej: Talla M · Varios colores',
                  border: OutlineInputBorder(),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sin stock'),
                subtitle: const Text(
                  'No aparecerá en la imagen final del catálogo',
                ),
                value: _sinStock,
                onChanged: (value) => setState(() => _sinStock = value),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  widget.existing == null ? 'Agregar' : 'Guardar cambios',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
