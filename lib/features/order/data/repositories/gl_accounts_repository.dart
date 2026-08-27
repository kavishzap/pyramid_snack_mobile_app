import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/cached_gl_accounts.dart';
import '../gl_account_codes.dart';

class GlAccountsRepository {
  GlAccountsRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<CachedGlAccounts> fetchForCurrentTenant() async {
    final tenantRow = await _client
        .from('tenants')
        .select('id, vat_registered, vat_rate')
        .eq('owner_id', _client.auth.currentUser!.id)
        .single();

    final tenantId = tenantRow['id']?.toString() ?? '';
    if (tenantId.isEmpty) {
      throw StateError('No restaurant found for this account.');
    }

    final accountsResponse = await _client
        .from('gl_accounts')
        .select('id, code')
        .eq('tenant_id', tenantId)
        .eq('is_active', true);

    final accountIdsByCode = <String, String>{};
    for (final row in accountsResponse as List) {
      final map = Map<String, dynamic>.from(row as Map);
      final code = map['code']?.toString().trim();
      final id = map['id']?.toString();
      if (code != null && code.isNotEmpty && id != null && id.isNotEmpty) {
        accountIdsByCode[code] = id;
      }
    }

    _ensureRequiredAccounts(accountIdsByCode);

    final nextJournalEntryNo = await _fetchNextJournalEntryNo(tenantId);

    return CachedGlAccounts(
      tenantId: tenantId,
      accountIdsByCode: accountIdsByCode,
      vatRegistered: tenantRow['vat_registered'] == true,
      vatRate: _toDouble(tenantRow['vat_rate']),
      nextJournalEntryNo: nextJournalEntryNo,
    );
  }

  void _ensureRequiredAccounts(Map<String, String> accountIdsByCode) {
    const required = {
      GlAccountCodes.cash: 'Cash on hand',
      GlAccountCodes.bank: 'Bank',
      GlAccountCodes.tradeReceivables: 'Trade receivables (sales control)',
      GlAccountCodes.restaurantSales: 'Restaurant sales',
      GlAccountCodes.outputVat: 'Output VAT payable',
    };

    for (final entry in required.entries) {
      if (!accountIdsByCode.containsKey(entry.key)) {
        throw StateError(
          'Missing GL account ${entry.key} (${entry.value}). '
          'Set up the chart of accounts in the back office.',
        );
      }
    }
  }

  Future<int> _fetchNextJournalEntryNo(String tenantId) async {
    final response = await _client
        .from('journal_entries')
        .select('entry_no')
        .eq('tenant_id', tenantId);

    var max = 0;
    for (final row in response as List) {
      final value = (row as Map<String, dynamic>)['entry_no'];
      final parsed = _parseSequential(value);
      if (parsed > max) max = parsed;
    }
    return max + 1;
  }

  int _parseSequential(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final match = RegExp(r'(\d+)$').firstMatch(value.toString().trim());
    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }
}
