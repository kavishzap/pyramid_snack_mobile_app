import '../gl_account_codes.dart';

class CachedGlAccounts {
  const CachedGlAccounts({
    required this.tenantId,
    required this.accountIdsByCode,
    required this.vatRegistered,
    required this.vatRate,
    required this.nextJournalEntryNo,
  });

  final String tenantId;
  final Map<String, String> accountIdsByCode;
  final bool vatRegistered;
  final double vatRate;
  final int nextJournalEntryNo;

  String? accountId(String code) => accountIdsByCode[code];

  String requireAccountId(String code, String label) {
    final id = accountId(code);
    if (id == null || id.isEmpty) {
      throw StateError('Missing GL account $code ($label) in local cache.');
    }
    return id;
  }

  String get cashAccountId =>
      requireAccountId(GlAccountCodes.cash, 'Cash on hand');

  String get bankAccountId => requireAccountId(GlAccountCodes.bank, 'Bank');

  String get receivablesAccountId => requireAccountId(
        GlAccountCodes.tradeReceivables,
        'Trade receivables (sales control)',
      );

  String get salesAccountId =>
      requireAccountId(GlAccountCodes.restaurantSales, 'Restaurant sales');

  String? get vatAccountId => accountId(GlAccountCodes.outputVat);

  String? get salesDiscountAccountId =>
      accountId(GlAccountCodes.salesDiscounts);

  CachedGlAccounts copyWith({
    Map<String, String>? accountIdsByCode,
    bool? vatRegistered,
    double? vatRate,
    int? nextJournalEntryNo,
  }) {
    return CachedGlAccounts(
      tenantId: tenantId,
      accountIdsByCode: accountIdsByCode ?? this.accountIdsByCode,
      vatRegistered: vatRegistered ?? this.vatRegistered,
      vatRate: vatRate ?? this.vatRate,
      nextJournalEntryNo: nextJournalEntryNo ?? this.nextJournalEntryNo,
    );
  }

  Map<String, dynamic> toJson() => {
        'tenant_id': tenantId,
        'account_ids_by_code': accountIdsByCode,
        'vat_registered': vatRegistered,
        'vat_rate': vatRate,
        'next_journal_entry_no': nextJournalEntryNo,
      };

  factory CachedGlAccounts.fromJson(Map<String, dynamic> json) {
    final rawAccounts = json['account_ids_by_code'];
    final accounts = <String, String>{};
    if (rawAccounts is Map) {
      rawAccounts.forEach((key, value) {
        final code = key.toString().trim();
        final id = value?.toString().trim();
        if (code.isNotEmpty && id != null && id.isNotEmpty) {
          accounts[code] = id;
        }
      });
    }

    return CachedGlAccounts(
      tenantId: json['tenant_id']?.toString() ?? '',
      accountIdsByCode: accounts,
      vatRegistered: json['vat_registered'] == true,
      vatRate: _toDouble(json['vat_rate']),
      nextJournalEntryNo: _toInt(json['next_journal_entry_no']) ?? 1,
    );
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
