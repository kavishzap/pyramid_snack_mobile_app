import 'package:supabase_flutter/supabase_flutter.dart';

import '../bol_menu_config.dart';
import '../models/category_model.dart';
import '../models/menu_period.dart';
import '../models/product_model.dart';

class MenuRepository {
  MenuRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const addOnCategoryName = 'Add ons';

  static const _menuItemSelect =
      'id, tenant_id, category_id, name, description, allow_add_on, '
      'selling_price, manufactured_price, available_day, available_night, '
      'available_happy_hour, is_active, '
      'category:categories!category_id(name), '
      'menu_item_target_categories(category_id, categories!category_id(name))';

  static const _menuItemSelectLegacy =
      'id, tenant_id, category_id, name, description, allow_add_on, '
      'selling_price, manufactured_price, available_day, available_night, '
      'available_happy_hour, is_active, categories(name)';

  Future<List<CategoryModel>> getCategories() async {
    final response = await _client
        .from('categories')
        .select('id, tenant_id, name, description, sort_order')
        .order('sort_order', ascending: true);

    return (response as List)
        .map((item) => CategoryModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<ProductModel>> getProducts({required MenuPeriod period}) async {
    try {
      final response = await _client
          .from('menu_items')
          .select(_menuItemSelect)
          .eq('is_active', true)
          .eq(period.filterColumn, true)
          .order('name', ascending: true);

      return _mapProducts(response);
    } catch (_) {
      try {
        final response = await _client
            .from('menu_items')
            .select(_menuItemSelectLegacy)
            .eq('is_active', true)
            .eq(period.filterColumn, true)
            .order('name', ascending: true);

        return _mapProducts(response);
      } catch (_) {
        final response = await _client
            .from('menu_items')
            .select(
              'id, tenant_id, category_id, name, description, allow_add_on, '
              'selling_price, manufactured_price, available_day, available_night, '
              'available_happy_hour, is_active',
            )
            .eq('is_active', true)
            .eq(period.filterColumn, true)
            .order('name', ascending: true);

        return _mapProducts(response);
      }
    }
  }

  Future<List<ProductModel>> getAddOnItems() async {
    final categories = await getCategories();
    final addOnCategoryIds = categories
        .where((category) => isAddOnCategoryName(category.categoryName))
        .map((category) => category.id)
        .toList();

    if (addOnCategoryIds.isEmpty) return const [];

    final names = {
      for (final category in categories) category.id: category.categoryName,
    };

    try {
      final response = await _client
          .from('menu_items')
          .select(_menuItemSelect)
          .eq('is_active', true)
          .inFilter('category_id', addOnCategoryIds)
          .order('name', ascending: true);

      return _mapProducts(response, categoryNames: names);
    } catch (_) {
      final response = await _client
          .from('menu_items')
          .select(_menuItemSelectLegacy)
          .eq('is_active', true)
          .inFilter('category_id', addOnCategoryIds)
          .order('name', ascending: true);

      return _mapProducts(response, categoryNames: names);
    }
  }

  Future<List<ProductModel>> getBolSourceProducts() async {
    final categories = await getCategories();
    final sourceCategoryIds = categories
        .where(BolMenuConfig.isSourceCategory)
        .map((category) => category.id)
        .toList();

    if (sourceCategoryIds.isEmpty) return const [];

    final names = {
      for (final category in categories) category.id: category.categoryName,
    };

    try {
      final response = await _client
          .from('menu_items')
          .select(_menuItemSelect)
          .eq('is_active', true)
          .inFilter('category_id', sourceCategoryIds)
          .order('name', ascending: true);

      return _mapProducts(response, categoryNames: names);
    } catch (_) {
      final response = await _client
          .from('menu_items')
          .select(_menuItemSelectLegacy)
          .eq('is_active', true)
          .inFilter('category_id', sourceCategoryIds)
          .order('name', ascending: true);

      return _mapProducts(response, categoryNames: names);
    }
  }

  static List<ProductModel> _mapProducts(
    dynamic response, {
    Map<String, String>? categoryNames,
  }) {
    return (response as List).map((item) {
      final json = Map<String, dynamic>.from(item as Map);
      if (categoryNames != null) {
        final categoryId = json['category_id']?.toString();
        json['product_category'] = categoryNames[categoryId];
      }
      return ProductModel.fromJson(json);
    }).toList();
  }

  static bool isAddOnProduct(
    ProductModel product, {
    List<CategoryModel> categories = const [],
  }) {
    if (isAddOnCategoryName(product.productCategory ?? '')) return true;

    final categoryId = product.categoryId;
    if (categoryId == null || categoryId.isEmpty || categories.isEmpty) {
      return false;
    }

    return categories.any(
      (category) =>
          category.id == categoryId &&
          isAddOnCategoryName(category.categoryName),
    );
  }

  static String? addOnCategoryLabel(List<CategoryModel> categories) {
    for (final category in categories) {
      if (isAddOnCategoryName(category.categoryName)) {
        return category.categoryName;
      }
    }
    return null;
  }

  static bool addOnTargetsCategory({
    required ProductModel addOn,
    required List<CategoryModel> categories,
    String? categoryId,
    String? categoryName,
  }) {
    if (!isAddOnProduct(addOn, categories: categories)) return false;

    final parentCategoryId = categoryId?.trim();
    if (parentCategoryId != null &&
        parentCategoryId.isNotEmpty &&
        addOn.targetCategoryIds.contains(parentCategoryId)) {
      return true;
    }

    final parentName = (categoryName ?? '').trim();
    if (parentName.isEmpty) return false;

    final normalizedParent = _normalizeCategoryName(parentName);
    return addOn.targetCategoryNames.any(
      (name) => _normalizeCategoryName(name) == normalizedParent,
    );
  }

  static String _normalizeCategoryName(String name) {
    return name.trim().toLowerCase();
  }

  static bool isAddOnCategoryName(String name) {
    final normalized =
        name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return normalized == 'addon' ||
        normalized == 'addons' ||
        normalized == 'adon' ||
        normalized == 'adons';
  }
}
