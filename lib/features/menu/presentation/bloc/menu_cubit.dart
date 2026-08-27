import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/menu_period.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/menu_repository.dart';
import 'menu_state.dart';

class MenuCubit extends Cubit<MenuState> {
  MenuCubit({required MenuRepository repository})
      : _repository = repository,
        super(const MenuState());

  final MenuRepository _repository;

  Future<void> loadMenu({required MenuPeriod period}) async {
    emit(
      state.copyWith(
        status: MenuStatus.loading,
        period: period,
        selectedCategory: allCategoryId,
        searchQuery: '',
        clearError: true,
      ),
    );

    try {
      final categories = await _repository.getCategories();
      var products = await _repository.getProducts(period: period);
      final addOnItems = await _repository.getAddOnItems();
      final bolSourceItems = period == MenuPeriod.day
          ? await _repository.getBolSourceProducts()
          : const <ProductModel>[];

      final names = {
        for (final category in categories) category.id: category.categoryName,
      };
      products = products
          .map((product) {
            final name = product.productCategory;
            if (name != null && name.isNotEmpty) return product;
            return product.copyWith(productCategory: names[product.categoryId]);
          })
          .toList();

      final byId = {for (final product in products) product.id: product};
      for (final addOn in addOnItems) {
        byId.putIfAbsent(addOn.id, () => addOn);
      }
      for (final bolItem in bolSourceItems) {
        byId.putIfAbsent(bolItem.id, () => bolItem);
      }
      products = byId.values.toList();

      final nextState = state.copyWith(
        status: MenuStatus.loaded,
        period: period,
        categories: categories,
        products: products,
        clearError: true,
      );

      emit(_applyFilters(nextState));
    } catch (_) {
      emit(
        state.copyWith(
          status: MenuStatus.error,
          period: period,
          errorMessage: 'Could not load menu. Please try again.',
        ),
      );
    }
  }

  void selectCategory(String category) {
    emit(_applyFilters(state.copyWith(selectedCategory: category)));
  }

  void updateSearch(String query) {
    emit(_applyFilters(state.copyWith(searchQuery: query)));
  }

  void updateSort(ProductSortOption option) {
    emit(_applyFilters(state.copyWith(sortOption: option)));
  }

  List<ProductModel> addOnProductsFor(ProductModel parent) {
    var categoryId = parent.categoryId;
    var categoryName = parent.productCategory;

    if ((categoryName == null || categoryName.trim().isEmpty) &&
        categoryId != null &&
        categoryId.isNotEmpty) {
      for (final category in state.categories) {
        if (category.id == categoryId) {
          categoryName = category.categoryName;
          break;
        }
      }
    }

    return state.products
        .where(
          (product) => MenuRepository.addOnTargetsCategory(
            addOn: product,
            categories: state.categories,
            categoryId: categoryId,
            categoryName: categoryName,
          ),
        )
        .toList();
  }

  String get addOnCategoryLabel =>
      MenuRepository.addOnCategoryLabel(state.categories) ??
      MenuRepository.addOnCategoryName;

  MenuState _applyFilters(MenuState current) {
    final period = current.period;
    final selectedId = current.selectedCategory;
    final selectedCategory = selectedId == allCategoryId
        ? null
        : current.menuCategories.where((category) => category.id == selectedId);
    final selected = selectedCategory != null && selectedCategory.isNotEmpty
        ? selectedCategory.first
        : null;

    if (selectedId != allCategoryId && selected == null) {
      current = current.copyWith(selectedCategory: allCategoryId);
    }

    var filtered = current.products
        .where(current.isMenuProduct)
        .where((product) => period == null || product.isAvailableFor(period))
        .toList();

    if (selected != null) {
      filtered = filtered
          .where((product) => current.productBelongsTo(product, selected))
          .toList();
    }

    final query = current.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered
          .where(
            (product) => product.productName.toLowerCase().contains(query),
          )
          .toList();
    }

    switch (current.sortOption) {
      case ProductSortOption.nameAsc:
        filtered.sort(
          (a, b) => a.productName
              .toLowerCase()
              .compareTo(b.productName.toLowerCase()),
        );
      case ProductSortOption.nameDesc:
        filtered.sort(
          (a, b) => b.productName
              .toLowerCase()
              .compareTo(a.productName.toLowerCase()),
        );
      case ProductSortOption.priceLowHigh:
        filtered.sort(
          (a, b) => a.productSellingPrice.compareTo(b.productSellingPrice),
        );
      case ProductSortOption.priceHighLow:
        filtered.sort(
          (a, b) => b.productSellingPrice.compareTo(a.productSellingPrice),
        );
    }

    return current.copyWith(filteredProducts: filtered);
  }
}
