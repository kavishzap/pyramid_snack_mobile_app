import 'package:equatable/equatable.dart';

class CategoryModel extends Equatable {
  const CategoryModel({
    required this.id,
    required this.categoryName,
    this.tenantId,
    this.categoryCompanyEmail = '',
    this.categoryDescription,
    this.sortOrder = 0,
  });

  final String id;
  final String categoryName;
  final String? tenantId;
  final String categoryCompanyEmail;
  final String? categoryDescription;
  final int sortOrder;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id']?.toString() ?? '',
      categoryName:
          json['name'] as String? ?? json['category_name'] as String? ?? '',
      tenantId: json['tenant_id'] as String?,
      categoryCompanyEmail: json['category_company_email'] as String? ?? '',
      categoryDescription:
          json['description'] as String? ?? json['category_description'] as String?,
      sortOrder: _parseInt(json['sort_order']),
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  List<Object?> get props => [
        id,
        categoryName,
        tenantId,
        categoryCompanyEmail,
        categoryDescription,
        sortOrder,
      ];
}
