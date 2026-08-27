import 'package:equatable/equatable.dart';

import '../../data/bol_menu_config.dart';
import '../../data/models/category_model.dart';
import '../../data/models/menu_period.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/menu_repository.dart';

enum ProductSortOption {
  nameAsc,
  nameDesc,
  priceLowHigh,
  priceHighLow,
}

extension ProductSortOptionLabel on ProductSortOption {
  String get label {
    switch (this) {
      case ProductSortOption.nameAsc:
        return 'Alphabetical A-Z';
      case ProductSortOption.nameDesc:
        return 'Alphabetical Z-A';
      case ProductSortOption.priceLowHigh:
        return 'Price Low to High';
      case ProductSortOption.priceHighLow:
        return 'Price High to Low';
    }
  }
}

enum MenuStatus { initial, loading, loaded, error }

const allCategoryId = 'All';

int _compareCategoryNames(CategoryModel a, CategoryModel b) {
  return a.categoryName
      .trim()
      .toLowerCase()
      .compareTo(b.categoryName.trim().toLowerCase());
}

class MenuState extends Equatable {
  const MenuState({
    this.status = MenuStatus.initial,
    this.period,
    this.categories = const [],
    this.products = const [],
    this.filteredProducts = const [],
    this.selectedCategory = allCategoryId,
    this.searchQuery = '',
    this.sortOption = ProductSortOption.nameAsc,
    this.errorMessage,
  });

  final MenuStatus status;
  final MenuPeriod? period;
  final List<CategoryModel> categories;
  final List<ProductModel> products;
  final List<ProductModel> filteredProducts;
  final String selectedCategory;
  final String searchQuery;
  final ProductSortOption sortOption;
  final String? errorMessage;

  bool _matchesPeriod(ProductModel product) {
    final current = period;
    if (current == null) return true;
    return product.isAvailableFor(current);
  }

  bool isMenuProduct(ProductModel product) {
    if (BolMenuConfig.isSourceCategoryName(product.productCategory ?? '')) {
      return false;
    }

    final categoryId = product.categoryId;
    if (categoryId != null && categoryId.isNotEmpty) {
      final isBolSourceCategory = categories.any(
        (category) =>
            category.id == categoryId && BolMenuConfig.isSourceCategory(category),
      );
      if (isBolSourceCategory) return false;
    }

    return !MenuRepository.isAddOnProduct(
      product,
      categories: categories,
    );
  }

  bool productBelongsTo(ProductModel product, CategoryModel category) {
    if (product.categoryId != null &&
        product.categoryId!.isNotEmpty &&
        product.categoryId == category.id) {
      return true;
    }
    return (product.productCategory ?? '').trim().toLowerCase() ==
        category.categoryName.trim().toLowerCase();
  }

  List<ProductModel> get visibleMenuProducts => products
      .where((product) => isMenuProduct(product) && _matchesPeriod(product))
      .toList();

  int get totalVisibleCount => visibleMenuProducts.length;

  int countForCategory(CategoryModel category) {
    return visibleMenuProducts
        .where((product) => productBelongsTo(product, category))
        .length;
  }

  List<CategoryModel> get menuCategories {
    final withItems = categories
        .where(
          (category) {
            if (MenuRepository.isAddOnCategoryName(category.categoryName)) {
              return false;
            }
            if (BolMenuConfig.isSourceCategory(category)) {
              return false;
            }
            if (BolMenuConfig.isBolCategory(category)) {
              return BolMenuConfig.isBolAvailableFor(period);
            }
            return countForCategory(category) > 0;
          },
        )
        .toList()
      ..sort(_compareCategoryNames);

    if (withItems.isNotEmpty) return withItems;

    final names = <String>{};
    final fallback = <CategoryModel>[];
    for (final product in visibleMenuProducts) {
      final name = (product.productCategory ?? '').trim();
      if (name.isEmpty ||
          MenuRepository.isAddOnCategoryName(name) ||
          BolMenuConfig.isSourceCategoryName(name)) {
        continue;
      }
      if (!names.add(name.toLowerCase())) continue;
      fallback.add(
        CategoryModel(
          id: product.categoryId ?? name,
          categoryName: name,
        ),
      );
    }
    fallback.sort(_compareCategoryNames);
    return fallback;
  }

  bool get hasCategories => menuCategories.isNotEmpty;
  bool get hasProducts => visibleMenuProducts.isNotEmpty;
  bool get hasSearchQuery => searchQuery.trim().isNotEmpty;
  bool get hasResults => filteredProducts.isNotEmpty;

  MenuState copyWith({
    MenuStatus? status,
    MenuPeriod? period,
    List<CategoryModel>? categories,
    List<ProductModel>? products,
    List<ProductModel>? filteredProducts,
    String? selectedCategory,
    String? searchQuery,
    ProductSortOption? sortOption,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MenuState(
      status: status ?? this.status,
      period: period ?? this.period,
      categories: categories ?? this.categories,
      products: products ?? this.products,
      filteredProducts: filteredProducts ?? this.filteredProducts,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
      sortOption: sortOption ?? this.sortOption,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        period,
        categories,
        products,
        filteredProducts,
        selectedCategory,
        searchQuery,
        sortOption,
        errorMessage,
      ];
}
