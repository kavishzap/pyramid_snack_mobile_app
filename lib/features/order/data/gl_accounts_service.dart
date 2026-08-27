import 'package:supabase_flutter/supabase_flutter.dart';

import 'gl_account_codes.dart';
import 'local_gl_accounts_service.dart';
import 'models/cached_gl_accounts.dart';
import 'repositories/gl_accounts_repository.dart';

class GlAccountsService {
  GlAccountsService({
    GlAccountsRepository? repository,
    LocalGlAccountsService? localService,
    SupabaseClient? client,
  })  : _repository = repository ?? GlAccountsRepository(),
        _local = localService ?? LocalGlAccountsService(),
        _client = client ?? Supabase.instance.client;

  final GlAccountsRepository _repository;
  final LocalGlAccountsService _local;
  final SupabaseClient _client;

  Future<CachedGlAccounts?> syncForCurrentTenant() async {
    final accounts = await _repository.fetchForCurrentTenant();
    await _local.save(accounts);
    return accounts;
  }

  Future<CachedGlAccounts?> getCached() => _local.load();

  Future<CachedGlAccounts> requireCached() async {
    final cached = await _local.load();
    if (cached == null) {
      throw StateError(
        'Sales GL accounts are not loaded. Sign in again to refresh.',
      );
    }
    return cached;
  }

  Future<String> reserveJournalEntryNo() async {
    final cached = await requireCached();
    final entryNo = '${cached.nextJournalEntryNo}';
    await _local.save(
      cached.copyWith(nextJournalEntryNo: cached.nextJournalEntryNo + 1),
    );
    return entryNo;
  }

  Future<void> clearCache() => _local.clear();

  String debitAccountId(
    CachedGlAccounts accounts, {
    String paymentMethod = 'cash',
  }) {
    return switch (paymentMethod) {
      'bank' => accounts.bankAccountId,
      'credit' => accounts.receivablesAccountId,
      _ => accounts.cashAccountId,
    };
  }

  String? vatAccountId(CachedGlAccounts accounts) {
    return accounts.accountId(GlAccountCodes.outputVat);
  }

  Future<String> postSaleJournalForOrder({
    required String tenantId,
    required String orderId,
    required String orderNumber,
    required double totalAmount,
    double subtotalAmount = 0,
    double discountAmount = 0,
    required String clientName,
    required DateTime entryDate,
    String? createdBy,
    String paymentMethod = 'cash',
  }) async {
    if (totalAmount <= 0) return '';

    var accounts = await getCached();
    if (accounts == null || accounts.tenantId != tenantId) {
      accounts = await syncForCurrentTenant();
    }
    if (accounts == null) {
      throw StateError(
        'Sales GL accounts are not loaded. Sign in again to refresh.',
      );
    }

    final netGross = _round(totalAmount);
    final subtotalGross =
        subtotalAmount > 0 ? _round(subtotalAmount) : netGross;
    final discountGross = _round(discountAmount);
    final salesDiscountAccountId = accounts.salesDiscountAccountId;
    final useExplicitDiscount =
        discountGross > 0 && salesDiscountAccountId != null;

    final debitGlAccountId = debitAccountId(
      accounts,
      paymentMethod: paymentMethod,
    );
    final salesAccountId = accounts.salesAccountId;
    final outputVatAccountId = accounts.vatAccountId;

    final entryNo = await reserveJournalEntryNo();
    final journal = await _client
        .from('journal_entries')
        .insert({
          'tenant_id': tenantId,
          'entry_no': entryNo,
          'entry_date': _formatDate(entryDate),
          'source': 'sale',
          'source_ref': orderNumber,
          'memo': discountGross > 0
              ? 'POS order $orderNumber (discount ${discountGross.toStringAsFixed(2)})'
              : 'POS order $orderNumber',
          if (createdBy != null) 'created_by': createdBy,
        })
        .select('id')
        .single();

    final journalId = journal['id']?.toString();
    if (journalId == null || journalId.isEmpty) {
      throw StateError('Could not create journal entry for order.');
    }

    final lines = <Map<String, dynamic>>[];
    var sortOrder = 0;

    if (useExplicitDiscount) {
      final subtotalVat = accounts.vatRegistered && accounts.vatRate > 0
          ? _round(_vatFromGross(subtotalGross, accounts.vatRate))
          : 0.0;
      var subtotalNetSales = _round(subtotalGross - subtotalVat);
      if (subtotalVat > 0) {
        final imbalance = _round(subtotalGross - subtotalNetSales - subtotalVat);
        if (imbalance != 0) {
          subtotalNetSales = _round(subtotalNetSales + imbalance);
        }
      }

      final netVat = accounts.vatRegistered && accounts.vatRate > 0
          ? _round(_vatFromGross(netGross, accounts.vatRate))
          : 0.0;
      var netSales = _round(netGross - netVat);
      if (netVat > 0) {
        final imbalance = _round(netGross - netSales - netVat);
        if (imbalance != 0) {
          netSales = _round(netSales + imbalance);
        }
      }

      final discountNetSales = _round(subtotalNetSales - netSales);
      final discountVat = _round(subtotalVat - netVat);

      lines.add(_journalLine(
        tenantId: tenantId,
        journalId: journalId,
        accountId: debitGlAccountId,
        description: 'POS sale $orderNumber',
        partyName: clientName,
        debit: netGross,
        sortOrder: sortOrder++,
      ));

      if (accounts.vatRegistered && accounts.vatRate > 0) {
        if (discountNetSales > 0) {
          lines.add(_journalLine(
            tenantId: tenantId,
            journalId: journalId,
            accountId: salesDiscountAccountId,
            description: 'Trade discount on $orderNumber',
            partyName: clientName,
            debit: discountNetSales,
            sortOrder: sortOrder++,
          ));
        }
        if (discountVat > 0) {
          final vatAccountId = outputVatAccountId;
          if (vatAccountId == null || vatAccountId.isEmpty) {
            throw StateError('Missing GL account 2100 (Output VAT payable).');
          }
          lines.add(_journalLine(
            tenantId: tenantId,
            journalId: journalId,
            accountId: vatAccountId,
            description: 'VAT adjustment on discount $orderNumber',
            partyName: clientName,
            debit: discountVat,
            sortOrder: sortOrder++,
          ));
        }
        lines.add(_journalLine(
          tenantId: tenantId,
          journalId: journalId,
          accountId: salesAccountId,
          description: 'Restaurant sales $orderNumber',
          partyName: clientName,
          credit: subtotalNetSales,
          sortOrder: sortOrder++,
        ));
        final vatAccountId = outputVatAccountId;
        if (vatAccountId == null || vatAccountId.isEmpty) {
          throw StateError('Missing GL account 2100 (Output VAT payable).');
        }
        lines.add(_journalLine(
          tenantId: tenantId,
          journalId: journalId,
          accountId: vatAccountId,
          description: 'Output VAT on $orderNumber',
          partyName: clientName,
          credit: subtotalVat,
          sortOrder: sortOrder++,
        ));
      } else {
        lines.add(_journalLine(
          tenantId: tenantId,
          journalId: journalId,
          accountId: salesDiscountAccountId,
          description: 'Trade discount on $orderNumber',
          partyName: clientName,
          debit: discountGross,
          sortOrder: sortOrder++,
        ));
        lines.add(_journalLine(
          tenantId: tenantId,
          journalId: journalId,
          accountId: salesAccountId,
          description: 'Restaurant sales $orderNumber',
          partyName: clientName,
          credit: subtotalGross,
          sortOrder: sortOrder++,
        ));
      }
    } else {
      final vatAmount = accounts.vatRegistered && accounts.vatRate > 0
          ? _round(_vatFromGross(netGross, accounts.vatRate))
          : 0.0;
      var netSales = _round(netGross - vatAmount);
      if (vatAmount > 0) {
        final imbalance = _round(netGross - netSales - vatAmount);
        if (imbalance != 0) {
          netSales = _round(netSales + imbalance);
        }
      }

      if (vatAmount > 0 &&
          (outputVatAccountId == null || outputVatAccountId.isEmpty)) {
        throw StateError('Missing GL account 2100 (Output VAT payable).');
      }

      lines.add(_journalLine(
        tenantId: tenantId,
        journalId: journalId,
        accountId: debitGlAccountId,
        description: 'POS sale $orderNumber',
        partyName: clientName,
        debit: netGross,
        sortOrder: sortOrder++,
      ));
      lines.add(_journalLine(
        tenantId: tenantId,
        journalId: journalId,
        accountId: salesAccountId,
        description: 'Restaurant sales $orderNumber',
        partyName: clientName,
        credit: netSales,
        sortOrder: sortOrder++,
      ));
      if (vatAmount > 0) {
        lines.add(_journalLine(
          tenantId: tenantId,
          journalId: journalId,
          accountId: outputVatAccountId!,
          description: 'Output VAT on $orderNumber',
          partyName: clientName,
          credit: vatAmount,
          sortOrder: sortOrder++,
        ));
      }
    }

    await _client.from('journal_lines').insert(lines);
    return journalId;
  }

  Map<String, dynamic> _journalLine({
    required String tenantId,
    required String journalId,
    required String accountId,
    required String description,
    required String partyName,
    double debit = 0,
    double credit = 0,
    required int sortOrder,
  }) {
    return {
      'tenant_id': tenantId,
      'journal_id': journalId,
      'account_id': accountId,
      'description': description,
      'party_name': partyName,
      'debit': debit,
      'credit': credit,
      'sort_order': sortOrder,
    };
  }

  Future<void> deleteSaleJournal(String journalId) async {
    await _client.from('journal_lines').delete().eq('journal_id', journalId);
    await _client.from('journal_entries').delete().eq('id', journalId);
  }

  double _vatFromGross(double gross, double rate) {
    if (rate > 0 && rate <= 1) {
      return gross * rate / (1 + rate);
    }
    return gross * rate / (100 + rate);
  }

  double _round(double value) => double.parse(value.toStringAsFixed(2));

  String _formatDate(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
