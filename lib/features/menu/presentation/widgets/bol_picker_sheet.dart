import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/bol_menu_config.dart';
import '../../data/models/category_model.dart';
import '../../data/models/product_model.dart';
import 'product_image.dart';

Future<List<BolSelection>?> showBolPickerSheet({
  required BuildContext context,
  required int maxPieces,
  required List<ProductModel> products,
  required List<CategoryModel> sourceCategories,
}) {
  return showModalBottomSheet<List<BolSelection>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => _BolPickerSheet(
      maxPieces: maxPieces,
      products: products,
      sourceCategories: sourceCategories,
    ),
  );
}

class _BolPickerSheet extends StatefulWidget {
  const _BolPickerSheet({
    required this.maxPieces,
    required this.products,
    required this.sourceCategories,
  });

  final int maxPieces;
  final List<ProductModel> products;
  final List<CategoryModel> sourceCategories;

  @override
  State<_BolPickerSheet> createState() => _BolPickerSheetState();
}

class _BolPickerSheetState extends State<_BolPickerSheet> {
  final Map<String, int> _quantities = {};

  int get _selectedTotal =>
      _quantities.values.fold(0, (sum, quantity) => sum + quantity);

  bool get _canIncrement => _selectedTotal < widget.maxPieces;

  void _increment(ProductModel product) {
    if (!_canIncrement) return;
    setState(() {
      _quantities[product.id] = (_quantities[product.id] ?? 0) + 1;
    });
  }

  void _decrement(ProductModel product) {
    final current = _quantities[product.id] ?? 0;
    if (current <= 0) return;
    setState(() {
      if (current <= 1) {
        _quantities.remove(product.id);
      } else {
        _quantities[product.id] = current - 1;
      }
    });
  }

  List<BolSelection> _buildSelection() {
    return widget.products
        .where((product) => (_quantities[product.id] ?? 0) > 0)
        .map(
          (product) => BolSelection(
            product: product,
            quantity: _quantities[product.id] ?? 0,
          ),
        )
        .toList();
  }

  List<CategoryModel> get _sections {
    final groupedNames = widget.products
        .map((product) => (product.productCategory ?? '').trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();

    final ordered = <String>[];
    for (final category in widget.sourceCategories) {
      final name = category.categoryName.trim();
      if (name.isNotEmpty && groupedNames.contains(name)) {
        ordered.add(name);
      }
    }

    for (final name in groupedNames) {
      if (!ordered.contains(name)) ordered.add(name);
    }

    if (ordered.isEmpty) {
      return const [
        CategoryModel(id: 'dim-sum', categoryName: 'dim-sum/pièce'),
        CategoryModel(id: 'boulettes', categoryName: 'boulettes/pièce'),
      ];
    }

    return ordered
        .map((name) => CategoryModel(id: name, categoryName: name))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Build your BOL',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose up to ${widget.maxPieces} pieces',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedTotal == widget.maxPieces
                          ? AppColors.successSoft
                          : AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$_selectedTotal / ${widget.maxPieces}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _selectedTotal == widget.maxPieces
                            ? AppColors.success
                            : AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: widget.products.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'No dim-sum or boulette items are available right now.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                      children: [
                        for (final category in _sections) ...[
                          _CategoryHeader(title: category.categoryName),
                          const SizedBox(height: 8),
                          ...widget.products
                              .where(
                                (product) =>
                                    BolMenuConfig.isSourceCategoryName(
                                      product.productCategory ?? '',
                                    ) &&
                                    BolMenuConfig.isSourceCategoryName(
                                      category.categoryName,
                                    ) &&
                                    BolMenuConfig.categoryNamesMatch(
                                      product.productCategory ?? '',
                                      category.categoryName,
                                    ),
                              )
                              .map(
                                (product) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _BolProductRow(
                                    product: product,
                                    quantity: _quantities[product.id] ?? 0,
                                    canIncrement: _canIncrement,
                                    onIncrement: () => _increment(product),
                                    onDecrement: () => _decrement(product),
                                  ),
                                ),
                              ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Cancel',
                      variant: AppButtonVariant.outline,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'Add to cart',
                      isEnabled: _selectedTotal > 0,
                      onPressed: _selectedTotal > 0
                          ? () => Navigator.pop(context, _buildSelection())
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _BolProductRow extends StatelessWidget {
  const _BolProductRow({
    required this.product,
    required this.quantity,
    required this.canIncrement,
    required this.onIncrement,
    required this.onDecrement,
  });

  final ProductModel product;
  final int quantity;
  final bool canIncrement;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: quantity > 0 ? AppColors.accent : AppColors.border,
          width: quantity > 0 ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          ProductImage(
            image: product.productImage,
            width: 44,
            height: 44,
            iconSize: 18,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.productName,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  CurrencyFormatter.format(product.productSellingPrice),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: quantity > 0 ? onDecrement : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
          IconButton(
            onPressed: canIncrement ? onIncrement : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}
