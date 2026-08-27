import 'models/cart_bol_selection.dart';
import 'models/category_model.dart';
import 'models/menu_period.dart';
import 'models/product_model.dart';

class BolSelection {
  const BolSelection({
    required this.product,
    required this.quantity,
  });

  final ProductModel product;
  final int quantity;
}

class BolMenuConfig {
  BolMenuConfig._();

  static const bolCategoryName = 'BOL';
  static const pieceOptions = [5, 10, 15, 20, 25, 30];

  static bool isBolCategoryName(String name) {
    return _normalizeCategoryName(name) == 'bol';
  }

  static bool isSourceCategoryName(String name) {
    final normalized = _normalizeCategoryName(name);
    return normalized == 'dimsumpiece' || normalized == 'boulettespiece';
  }

  static bool isBolAvailableFor(MenuPeriod? period) {
    return period == MenuPeriod.day;
  }

  static bool isBolCategory(CategoryModel category) {
    return isBolCategoryName(category.categoryName);
  }

  static bool isSourceCategory(CategoryModel category) {
    return isSourceCategoryName(category.categoryName);
  }

  static List<ProductModel> sourceProducts({
    required List<CategoryModel> categories,
    required List<ProductModel> products,
  }) {
    final eligible = products.where((product) {
      final categoryName = product.productCategory ?? '';
      if (isAddOnCategoryName(categoryName)) return false;
      return product.isActive;
    }).toList();

    final sourceCategories =
        categories.where(isSourceCategory).toList(growable: false);

    if (sourceCategories.isEmpty) {
      return eligible
          .where(
            (product) => isSourceCategoryName(product.productCategory ?? ''),
          )
          .toList()
        ..sort(
          (a, b) => a.productName.toLowerCase().compareTo(
                b.productName.toLowerCase(),
              ),
        );
    }

    final matched = <ProductModel>[];
    for (final category in sourceCategories) {
      matched.addAll(
        eligible.where(
          (product) => _productBelongsTo(product, category),
        ),
      );
    }

    final seen = <String>{};
    return matched.where((product) => seen.add(product.id)).toList()
      ..sort(
        (a, b) => a.productName.toLowerCase().compareTo(
              b.productName.toLowerCase(),
            ),
      );
  }

  static ProductModel? tierProduct({
    required List<CategoryModel> categories,
    required List<ProductModel> products,
    required int amount,
  }) {
    final bolCategory = categories.where(isBolCategory).firstOrNull;
    if (bolCategory == null) return null;

    final candidates = products
        .where((product) => _productBelongsTo(product, bolCategory))
        .toList();

    for (final product in candidates) {
      if (tierAmountFromName(product.productName) == amount) {
        return product;
      }
    }

    return candidates.isNotEmpty ? candidates.first : null;
  }

  static bool isAddOnCategoryName(String name) {
    final normalized =
        name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return normalized == 'addon' ||
        normalized == 'addons' ||
        normalized == 'adon' ||
        normalized == 'adons';
  }

  static bool _productBelongsTo(
    ProductModel product,
    CategoryModel category,
  ) {
    if (product.categoryId != null &&
        product.categoryId!.isNotEmpty &&
        product.categoryId == category.id) {
      return true;
    }

    final productCategory = product.productCategory ?? '';
    if (productCategory.trim().isEmpty) return false;

    return _normalizeCategoryName(productCategory) ==
        _normalizeCategoryName(category.categoryName);
  }

  static int? tierAmountFromName(String name) {
    final match = RegExp(r'(\d+)').firstMatch(name);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static double totalPrice(List<BolSelection> selections) {
    return selections.fold(
      0.0,
      (sum, selection) =>
          sum + selection.product.productSellingPrice * selection.quantity,
    );
  }

  static String formatCartSelections(List<CartBolSelection> selections) {
    return selections
        .where((selection) => selection.quantity > 0)
        .map(
          (selection) =>
              '${selection.productName} x${selection.quantity}',
        )
        .join(', ');
  }

  static String formatSelections(List<BolSelection> selections) {
    return selections
        .where((selection) => selection.quantity > 0)
        .map(
          (selection) =>
              '${selection.product.productName} x${selection.quantity}',
        )
        .join(', ');
  }

  static bool categoryNamesMatch(String left, String right) {
    return _normalizeCategoryName(left) == _normalizeCategoryName(right);
  }

  static String _normalizeCategoryName(String name) {
    var value = name.trim().toLowerCase();
    const accents = {
      'à': 'a',
      'á': 'a',
      'â': 'a',
      'ä': 'a',
      'ã': 'a',
      'è': 'e',
      'é': 'e',
      'ê': 'e',
      'ë': 'e',
      'ì': 'i',
      'í': 'i',
      'î': 'i',
      'ï': 'i',
      'ò': 'o',
      'ó': 'o',
      'ô': 'o',
      'ö': 'o',
      'õ': 'o',
      'ù': 'u',
      'ú': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
    };
    for (final entry in accents.entries) {
      value = value.replaceAll(entry.key, entry.value);
    }
    return value.replaceAll(RegExp(r'[^a-z0-9]'), '');
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
