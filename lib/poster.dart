import 'package:material_ui/material_ui.dart';

import 'catalog_store.dart';
import 'product_image.dart';

/// Dimensiones lógicas de la lámina. Al exportar a ratio 3 se obtiene 1080x1920 px
/// (formato vertical 9:16 ideal para estados y chats de WhatsApp).
const double posterWidth = 360;
const double posterHeight = 640;
const double exportPixelRatio = 3;

class CatalogPoster extends StatelessWidget {
  final String businessName;
  final String subtitle;
  final Color accent;
  final List<Product> products;
  final int pageNumber;
  final int pageCount;
  final bool roundToThousands;

  const CatalogPoster({
    super.key,
    required this.businessName,
    required this.subtitle,
    required this.accent,
    required this.products,
    required this.pageNumber,
    required this.pageCount,
    this.roundToThousands = false,
  });

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: SizedBox(
        width: posterWidth,
        height: posterHeight,
        child: ColoredBox(
          color: const Color(0xFFF6F4EF),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: accent,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      businessName.trim().isEmpty
                          ? 'Mi Catálogo'
                          : businessName.trim(),
                      style: const TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle.trim(),
                        style: const TextStyle(
                          color: Color(0xE6FFFFFF),
                          fontSize: 12,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                  child: Column(
                    children: List.generate(3, (row) {
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: row < 2 ? 10 : 0),
                          child: Row(
                            children: List.generate(2, (col) {
                              final index = row * 2 + col;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: col == 0 ? 10 : 0,
                                  ),
                                  child: index < products.length
                                      ? _ProductCard(
                                          product: products[index],
                                          accent: accent,
                                          roundToThousands: roundToThousands,
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              );
                            }),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              SizedBox(
                height: 30,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Catálogo de productos',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF666666),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          'Página $pageNumber de $pageCount',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF666666),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final Product product;
  final Color accent;
  final bool roundToThousands;

  const _ProductCard({
    required this.product,
    required this.accent,
    required this.roundToThousands,
  });

  @override
  Widget build(BuildContext context) {
    final imageProvider = productImageProvider(product.imagePath);
    final shownPrice = roundToThousands
        ? roundArsThousands(product.price)
        : product.price;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE7E3DA)),
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: const Color(0xFFF0EEE9),
              child: imageProvider != null
                  ? Image(
                      image: ResizeImage.resizeIfNeeded(
                        1000,
                        null,
                        imageProvider,
                      ),
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (_, _, _) => const _PhotoPlaceholder(),
                    )
                  : const _PhotoPlaceholder(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 5, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F1F1F),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 12,
                  child: Text(
                    product.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: Color(0xFF666666),
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatArs(shownPrice),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: accent,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.image_outlined, size: 30, color: Color(0xFFB5B0A6)),
    );
  }
}
