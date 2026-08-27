import 'package:equatable/equatable.dart';

class CompanyModel extends Equatable {
  const CompanyModel({
    this.id,
    required this.companyUsername,
    this.companyLogo,
    this.address,
    this.email,
    this.phone,
    this.brn,
    this.vatRegistered = false,
    this.vatNumber,
    this.vatRate,
    this.currencyCode,
    this.isActive = true,
  });

  final String? id;
  final String companyUsername;
  final String? companyLogo;
  final String? address;
  final String? email;
  final String? phone;
  final String? brn;
  final bool vatRegistered;
  final String? vatNumber;
  final double? vatRate;
  final String? currencyCode;
  final bool isActive;

  String? get tenantId => id;

  bool get showsVat {
    final rate = vatRate;
    return vatRegistered && rate != null && rate > 0;
  }

  /// VAT portion already included in [amount].
  double vatIncludedIn(double amount) {
    final rate = vatRate;
    if (!showsVat || rate == null || rate <= 0) return 0;
    return amount * rate / (100 + rate);
  }

  factory CompanyModel.fromJson(Map<String, dynamic> json) {
    return CompanyModel(
      id: json['id'] as String?,
      companyUsername:
          json['name'] as String? ?? json['company_username'] as String? ?? '',
      companyLogo:
          json['logo_url'] as String? ?? json['company_logo'] as String?,
      address: json['address'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      brn: json['brn'] as String?,
      vatRegistered: _toBool(json['vat_registered']),
      vatNumber: json['vat_number'] as String?,
      vatRate: _toDouble(json['vat_rate']),
      currencyCode: json['currency_code'] as String?,
      isActive: _toBool(json['is_active'], fallback: true),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': companyUsername,
      'company_username': companyUsername,
      'logo_url': companyLogo,
      'company_logo': companyLogo,
      'address': address,
      'email': email,
      'phone': phone,
      'brn': brn,
      'vat_registered': vatRegistered,
      'vat_number': vatNumber,
      'vat_rate': vatRate,
      'currency_code': currencyCode,
      'is_active': isActive,
    };
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  /// Postgres/JSON booleans can arrive as null, 0/1, or "true"/"false".
  static bool _toBool(dynamic value, {bool fallback = false}) {
    if (value == true) return true;
    if (value == false) return false;
    if (value is num) return value != 0;
    final normalized = value?.toString().trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return fallback;
    if (normalized == 'true' ||
        normalized == '1' ||
        normalized == 't' ||
        normalized == 'yes') {
      return true;
    }
    if (normalized == 'false' ||
        normalized == '0' ||
        normalized == 'f' ||
        normalized == 'no') {
      return false;
    }
    return fallback;
  }

  @override
  List<Object?> get props => [
        id,
        companyUsername,
        companyLogo,
        address,
        email,
        phone,
        brn,
        vatRegistered,
        vatNumber,
        vatRate,
        currencyCode,
        isActive,
      ];
}
