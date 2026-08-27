import 'package:equatable/equatable.dart';

import 'menu_period.dart';

class ProductModel extends Equatable {
  const ProductModel({
    required this.id,
    this.productCompanyEmail = '',
    required this.productName,
    this.productDescription,
    required this.productSellingPrice,
    this.productManufacturingPrice,
    this.productCode,
    this.productImage,
    this.productCategory,
    this.categoryId,
    this.productQty,
    this.day,
    this.evening,
    this.availableDay = false,
    this.availableNight = false,
    this.availableHappyHour = false,
    this.allowAddOn = false,
    this.targetCategoryIds = const [],
    this.targetCategoryNames = const [],
    this.isActive = true,
    this.supplier,
  });

  final String id;
  final String productCompanyEmail;
  final String productName;
  final String? productDescription;
  final double productSellingPrice;
  final double? productManufacturingPrice;
  final String? productCode;
  final String? productImage;
  final String? productCategory;
  final String? categoryId;
  final int? productQty;
  final bool? day;
  final bool? evening;
  final bool availableDay;
  final bool availableNight;
  final bool availableHappyHour;
  final bool allowAddOn;
  final List<String> targetCategoryIds;
  final List<String> targetCategoryNames;
  final bool isActive;
  final String? supplier;

  bool get isEveningProduct => availableNight || evening == true;

  bool isAvailableFor(MenuPeriod period) {
    switch (period) {
      case MenuPeriod.day:
        return availableDay || day == true;
      case MenuPeriod.night:
        return availableNight || evening == true;
      case MenuPeriod.happyHour:
        return availableHappyHour;
    }
  }

  ProductModel copyWith({String? productCategory}) {
    return ProductModel(
      id: id,
      productCompanyEmail: productCompanyEmail,
      productName: productName,
      productDescription: productDescription,
      productSellingPrice: productSellingPrice,
      productManufacturingPrice: productManufacturingPrice,
      productCode: productCode,
      productImage: productImage,
      productCategory: productCategory ?? this.productCategory,
      categoryId: categoryId,
      productQty: productQty,
      day: day,
      evening: evening,
      availableDay: availableDay,
      availableNight: availableNight,
      availableHappyHour: availableHappyHour,
      allowAddOn: allowAddOn,
      targetCategoryIds: targetCategoryIds,
      targetCategoryNames: targetCategoryNames,
      isActive: isActive,
      supplier: supplier,
    );
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final nestedCategoryName = _readCategoryName(json['category'] ?? json['categories']);
    final targets = _readTargetCategories(json['menu_item_target_categories']);

    final availableDay = _parseBool(
      json['available_day'] ?? json['day'],
    );
    final availableNight = _parseBool(
      json['available_night'] ?? json['evening'],
    );

    return ProductModel(
      id: json['id']?.toString() ?? '',
      productCompanyEmail: json['product_company_email'] as String? ?? '',
      productName:
          json['name'] as String? ?? json['product_name'] as String? ?? '',
      productDescription: json['description'] as String? ??
          json['product_description'] as String?,
      productSellingPrice: _parseDouble(
        json['selling_price'] ?? json['product_selling_price'],
      ),
      productManufacturingPrice: _parseNullableDouble(
        json['manufactured_price'] ?? json['product_manufacturing_price'],
      ),
      productCode: json['product_code'] as String?,
      productImage: json['product_image'] as String?,
      productCategory: nestedCategoryName ?? json['product_category'] as String?,
      categoryId: json['category_id']?.toString(),
      productQty: _parseNullableInt(json['product_qty']),
      day: _parseNullableBool(json['day']),
      evening: _parseNullableBool(json['evening']),
      availableDay: availableDay,
      availableNight: availableNight,
      availableHappyHour: _parseBool(json['available_happy_hour']),
      allowAddOn: _parseBool(json['allow_add_on']),
      targetCategoryIds: targets.$1,
      targetCategoryNames: targets.$2,
      isActive: json['is_active'] == null ? true : _parseBool(json['is_active']),
      supplier: json['supplier'] as String?,
    );
  }

  static String? _readCategoryName(dynamic nested) {
    if (nested is Map<String, dynamic>) {
      return nested['name'] as String?;
    }
    if (nested is List && nested.isNotEmpty) {
      final first = nested.first;
      if (first is Map<String, dynamic>) {
        return first['name'] as String?;
      }
    }
    return null;
  }

  static (List<String>, List<String>) _readTargetCategories(dynamic raw) {
    final ids = <String>[];
    final names = <String>[];
    if (raw is! List) return (ids, names);

    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final categoryId = map['category_id']?.toString();
      if (categoryId != null && categoryId.isNotEmpty) {
        ids.add(categoryId);
      }

      final categoryName = _readCategoryName(map['categories']);
      if (categoryName != null && categoryName.isNotEmpty) {
        names.add(categoryName);
      }
    }

    return (ids, names);
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static double? _parseNullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static bool _parseBool(dynamic value) {
    return _parseNullableBool(value) ?? false;
  }

  static bool? _parseNullableBool(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    final normalized = value.toString().trim().toLowerCase();
    if (normalized.isEmpty) return null;
    if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
      return true;
    }
    if (normalized == 'false' || normalized == '0' || normalized == 'no') {
      return false;
    }
    return null;
  }

  @override
  List<Object?> get props => [
        id,
        productCompanyEmail,
        productName,
        productDescription,
        productSellingPrice,
        productManufacturingPrice,
        productCode,
        productImage,
        productCategory,
        categoryId,
        productQty,
        day,
        evening,
        availableDay,
        availableNight,
        availableHappyHour,
        allowAddOn,
        targetCategoryIds,
        targetCategoryNames,
        isActive,
        supplier,
      ];
}
