import 'package:supabase_flutter/supabase_flutter.dart';

import '../cart_order_lines.dart';
import '../gl_accounts_service.dart';
import '../../../menu/presentation/bloc/cart_cubit.dart';
import '../models/order_line_item_model.dart';
import '../models/order_model.dart';

typedef KitchenOrderChanged = void Function(OrderModel order);
typedef KitchenOrderRemoved = void Function(String orderId);

class OrderRepository {
  OrderRepository({
    SupabaseClient? client,
    required GlAccountsService glAccountsService,
  })  : _client = client ?? Supabase.instance.client,
        _glAccountsService = glAccountsService;

  final SupabaseClient _client;
  final GlAccountsService _glAccountsService;
  RealtimeChannel? _kitchenOrdersChannel;
  String? _cachedTenantId;

  static const _kitchenWindow = Duration(hours: 24);
  static const _recentOrdersWindow = Duration(hours: 36);
  static const _orderSelect = '''
    id, tenant_id, order_number, client_name, table_number, dining_table_id,
    status, kitchen_done, order_date, order_time, subtotal_amount, discount_amount,
    total_amount, notes, created_by,
    created_at, updated_at,
    order_lines (
      id, menu_item_id, name, qty, unit_price, line_total, sort_order, status,
      order_line_addons (id, menu_item_id, name, price)
    )
  ''';

  static const _orderSelectLegacy = '''
    id, tenant_id, order_number, client_name, table_number, dining_table_id,
    status, order_date, order_time, subtotal_amount, discount_amount,
    total_amount, notes, created_by,
    created_at, updated_at,
    order_lines (
      id, menu_item_id, name, qty, unit_price, line_total, sort_order,
      order_line_addons (id, menu_item_id, name, price)
    )
  ''';

  Future<String> _tenantId() async {
    if (_cachedTenantId != null) return _cachedTenantId!;

    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const AuthException('No authenticated user found.');
    }

    final response = await _client
        .from('tenants')
        .select('id')
        .eq('owner_id', userId)
        .maybeSingle();

    final id = response?['id'] as String?;
    if (id == null || id.isEmpty) {
      throw const AuthException('No restaurant found for this account.');
    }

    _cachedTenantId = id;
    return id;
  }

  Future<({String orderNumber, String orderId, String? journalWarning})>
      createOrder({
    required List<CartItem> items,
    required int tableNumber,
    required String clientName,
    String? diningTableId,
    String? notes,
    double discountAmount = 0,
  }) async {
    if (items.isEmpty) {
      throw StateError('Cannot create an empty order.');
    }

    final tenantId = await _tenantId();
    final userId = _client.auth.currentUser?.id;
    final now = DateTime.now();
    final subtotal = _calculateTotal(items);
    final discount = _roundMoney(discountAmount.clamp(0, subtotal));
    final total = _roundMoney(subtotal - discount);
    if (total < 0) {
      throw StateError('Discount cannot exceed the order subtotal.');
    }
    final composedNotes = _composeNotes(notes, items);

    PostgrestException? lastError;
    final firstNumber = await _nextSequentialNumber(tenantId);
    for (var attempt = 0; attempt < 5; attempt++) {
      final sequential = firstNumber + attempt;
      final orderNumber = '$sequential';

      try {
        final order = await _insertOrder(
          tenantId: tenantId,
          orderNumber: orderNumber,
          clientName: clientName,
          tableNumber: tableNumber,
          diningTableId: diningTableId,
          status: 'new',
          orderDate: _formatDate(now),
          orderTime: _formatTime(now),
          subtotal: subtotal,
          discount: discount,
          total: total,
          notes: composedNotes,
          createdBy: userId,
        );

        final orderId = order['id'] as String;
        final formattedOrderNumber = 'ORD-$orderNumber';
        String? journalId;
        String? journalWarning;

        try {
          await _insertLines(
            tenantId: tenantId,
            orderId: orderId,
            items: items,
          );
        } catch (error) {
          await _deleteOrderCascade(orderId);
          rethrow;
        }

        try {
          journalId = await _glAccountsService.postSaleJournalForOrder(
            tenantId: tenantId,
            orderId: orderId,
            orderNumber: formattedOrderNumber,
            totalAmount: total,
            subtotalAmount: subtotal,
            discountAmount: discount,
            clientName: clientName,
            entryDate: now,
            createdBy: userId,
          );
        } catch (error) {
          if (journalId != null && journalId.isNotEmpty) {
            try {
              await _glAccountsService.deleteSaleJournal(journalId);
            } catch (_) {}
          }
          journalWarning = _formatError(error);
        }

        return (
          orderNumber: formattedOrderNumber,
          orderId: orderId,
          journalWarning: journalWarning,
        );
      } on PostgrestException catch (error) {
        lastError = error;
        if (!_isUniqueViolation(error) || attempt == 4) {
          rethrow;
        }
      }
    }

    throw lastError ?? StateError('Could not allocate an order number.');
  }

  Future<Map<String, dynamic>> _insertOrder({
    required String tenantId,
    required String orderNumber,
    required String clientName,
    required int tableNumber,
    String? diningTableId,
    required String status,
    required String orderDate,
    required String orderTime,
    required double subtotal,
    required double discount,
    required double total,
    String? notes,
    String? createdBy,
  }) async {
    final withDiscountColumns = <String, dynamic>{
      'tenant_id': tenantId,
      'order_number': orderNumber,
      'client_name': clientName,
      'table_number': tableNumber,
      if (diningTableId != null && diningTableId.isNotEmpty)
        'dining_table_id': diningTableId,
      'status': status,
      'order_date': orderDate,
      'order_time': orderTime,
      'subtotal_amount': subtotal,
      'discount_amount': discount,
      'total_amount': total,
      if (notes != null) 'notes': notes,
      if (createdBy != null) 'created_by': createdBy,
    };

    try {
      return await _client
          .from('orders')
          .insert(withDiscountColumns)
          .select('id, order_number')
          .single();
    } on PostgrestException catch (error) {
      if (!_isMissingDiscountColumns(error)) rethrow;

      final fallbackNotes = _notesWithDiscountFallback(
        notes: notes,
        discount: discount,
      );
      final legacyPayload = <String, dynamic>{
        'tenant_id': tenantId,
        'order_number': orderNumber,
        'client_name': clientName,
        'table_number': tableNumber,
        if (diningTableId != null && diningTableId.isNotEmpty)
          'dining_table_id': diningTableId,
        'status': status,
        'order_date': orderDate,
        'order_time': orderTime,
        'total_amount': total,
        if (fallbackNotes != null) 'notes': fallbackNotes,
        if (createdBy != null) 'created_by': createdBy,
      };

      return await _client
          .from('orders')
          .insert(legacyPayload)
          .select('id, order_number')
          .single();
    }
  }

  bool _isMissingDiscountColumns(PostgrestException error) {
    final message = '${error.message} ${error.details ?? ''}'.toLowerCase();
    return message.contains('discount_amount') ||
        message.contains('subtotal_amount') ||
        message.contains('schema cache');
  }

  String? _notesWithDiscountFallback({
    String? notes,
    required double discount,
  }) {
    if (discount <= 0) return notes;
    final discountLine = 'Discount: Rs ${discount.toStringAsFixed(2)}';
    if (notes == null || notes.trim().isEmpty) return discountLine;
    return '${notes.trim()}\n$discountLine';
  }

  Future<void> _insertLines({
    required String tenantId,
    required String orderId,
    required List<CartItem> items,
  }) async {
    final postLines = expandCartItemsForPosting(items);
    final linePayload = <Map<String, dynamic>>[];
    for (var index = 0; index < postLines.length; index++) {
      final line = postLines[index];
      linePayload.add({
        'tenant_id': tenantId,
        'order_id': orderId,
        'menu_item_id': line.menuItemId,
        'name': line.name,
        'qty': line.quantity,
        'unit_price': _roundMoney(line.unitPrice),
        'line_total': _roundMoney(line.lineTotal),
        'sort_order': index,
        'status': 'sent',
      });
    }

    List<dynamic> insertedLines;
    try {
      insertedLines = await _client
          .from('order_lines')
          .insert(linePayload)
          .select('id, sort_order');
    } on PostgrestException catch (error) {
      if (!_isMissingModificationColumns(error)) rethrow;
      final legacyPayload = [
        for (final row in linePayload)
          Map<String, dynamic>.from(row)..remove('status'),
      ];
      insertedLines = await _client
          .from('order_lines')
          .insert(legacyPayload)
          .select('id, sort_order');
    }

    final lineIdsBySort = <int, String>{};
    for (final row in insertedLines) {
      final map = row as Map<String, dynamic>;
      final sort = _toInt(map['sort_order']) ?? 0;
      final id = map['id']?.toString();
      if (id != null) lineIdsBySort[sort] = id;
    }

    final addonPayload = <Map<String, dynamic>>[];
    for (var index = 0; index < postLines.length; index++) {
      final lineId = lineIdsBySort[index];
      if (lineId == null) continue;

      for (final addon in postLines[index].addOns) {
        if (addon.quantity < 1) continue;
        addonPayload.add({
          'tenant_id': tenantId,
          'order_line_id': lineId,
          'menu_item_id': addon.productId,
          'name': addon.quantity > 1
              ? '${addon.name} ×${addon.quantity}'
              : addon.name,
          'price': addon.price,
        });
      }
    }

    if (addonPayload.isNotEmpty) {
      await _client.from('order_line_addons').insert(addonPayload);
    }
  }

  Future<int> _nextSequentialNumber(String tenantId) async {
    final response = await _client
        .from('orders')
        .select('order_number')
        .eq('tenant_id', tenantId);

    var max = 0;
    for (final row in response as List) {
      final value = (row as Map<String, dynamic>)['order_number'];
      final parsed = _parseSequential(value);
      if (parsed > max) max = parsed;
    }
    return max + 1;
  }

  Future<List<OrderModel>> getOrders() async {
    final tenantId = await _tenantId();
    final cutoff = DateTime.now().subtract(_recentOrdersWindow);

    // Full history with nested lines and add-ons is large enough to time out
    // the request. View Orders, compile, and split bill only need this window.
    return _fetchOrderList(
      (select) => _client
          .from('orders')
          .select(select)
          .eq('tenant_id', tenantId)
          .gte('created_at', cutoff.toUtc().toIso8601String())
          .order('created_at', ascending: false),
    );
  }

  Future<List<OrderModel>> getRecentOrders() async {
    final cutoff = DateTime.now().subtract(_recentOrdersWindow);

    return _fetchOrderList(
      (select) => _client
          .from('orders')
          .select(select)
          .gte('created_at', cutoff.toUtc().toIso8601String())
          .order('created_at', ascending: false),
    );
  }

  Future<List<OrderModel>> getOrdersLast48Hours() => getRecentOrders();

  /// Kept for callers that still expect the old name.
  Future<List<OrderModel>> getOrdersLast24Hours() => getRecentOrders();

  Future<List<OrderModel>> getPendingOrders() async {
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));

    final orders = await _fetchOrderList(
      (select) => _client
          .from('orders')
          .select(select)
          .eq('status', 'new')
          .gte('created_at', cutoff.toUtc().toIso8601String())
          .order('created_at', ascending: false),
    );
    return orders.where((order) => !order.kitchenDone).toList();
  }

  Future<OrderModel?> getOrderById(String orderId) async {
    final response = await _fetchOrderRow(
      (select) => _client
          .from('orders')
          .select(select)
          .eq('id', orderId)
          .maybeSingle(),
    );

    if (response == null) return null;
    return OrderModel.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<List<OrderModel>> _fetchOrderList(
    Future<dynamic> Function(String select) run,
  ) async {
    try {
      return _mapOrders(await run(_orderSelect));
    } on PostgrestException catch (error) {
      if (!_isMissingModificationColumns(error)) rethrow;
      return _mapOrders(await run(_orderSelectLegacy));
    }
  }

  Future<dynamic> _fetchOrderRow(
    Future<dynamic> Function(String select) run,
  ) async {
    try {
      return await run(_orderSelect);
    } on PostgrestException catch (error) {
      if (!_isMissingModificationColumns(error)) rethrow;
      return run(_orderSelectLegacy);
    }
  }

  bool _isMissingModificationColumns(PostgrestException error) {
    final message = '${error.message} ${error.details ?? ''}'.toLowerCase();
    return message.contains('kitchen_done') ||
        message.contains('order_lines.status') ||
        (message.contains('status') &&
            (message.contains('column') ||
                message.contains('col ') ||
                message.contains('schema cache')));
  }

  Never _throwModificationSchemaError() {
    throw StateError(
      'Run db/migrations/add_order_modification.sql in the Supabase SQL editor, then try again.',
    );
  }

  Future<void> completeOrder(String orderId) async {
    await _client
        .from('orders')
        .update({'status': 'completed'})
        .eq('id', orderId)
        .eq('status', 'new');
  }

  /// Kitchen finished the ticket. The bill stays open until Complete Bill.
  Future<void> markKitchenDone(String orderId) async {
    try {
      final order = await _requireOpenOrder(orderId);
      for (final item in order.items) {
        if (item.id.isEmpty || item.isCancelled || item.isServed) continue;
        await _client
            .from('order_lines')
            .update({'status': 'served'})
            .eq('id', item.id);
      }
      await _client
          .from('orders')
          .update({'kitchen_done': true})
          .eq('id', orderId)
          .eq('status', 'new');
    } on PostgrestException catch (error) {
      if (!_isMissingModificationColumns(error)) rethrow;
      await completeOrder(orderId);
    }
  }

  Future<void> markLineServed(String orderId, String lineId) async {
    try {
      await _requireOpenOrder(orderId);
      await _client
          .from('order_lines')
          .update({'status': 'served'})
          .eq('id', lineId)
          .eq('order_id', orderId)
          .eq('status', 'sent');
    } on PostgrestException catch (error) {
      if (_isMissingModificationColumns(error)) _throwModificationSchemaError();
      rethrow;
    }
  }

  Future<void> updateLineQuantity({
    required String orderId,
    required String lineId,
    required int quantity,
  }) async {
    if (quantity < 1) {
      throw StateError('Quantity must be at least 1.');
    }
    final order = await _requireOpenOrder(orderId);
    final item = _lineById(order, lineId);
    if (!item.canChangeQuantity) {
      throw StateError('Only items that have not been served can change quantity.');
    }

    final unitTotal = item.quantity <= 0
        ? item.computedLineTotal
        : item.computedLineTotal / item.quantity;
    await _client.from('order_lines').update({
      'qty': quantity,
      'line_total': _roundMoney(unitTotal * quantity),
    }).eq('id', lineId);

    await _setKitchenDone(orderId, false);
    await _recalculateOpenOrder(orderId);
  }

  Future<void> updateLinePrice({
    required String orderId,
    required String lineId,
    required double unitPrice,
  }) async {
    if (unitPrice < 0) {
      throw StateError('Price cannot be negative.');
    }
    final order = await _requireOpenOrder(orderId);
    final item = _lineById(order, lineId);
    if (item.isCancelled) {
      throw StateError('A cancelled item cannot change price.');
    }

    final price = _roundMoney(unitPrice);
    final lineTotal = _roundMoney((price + item.addOnUnitExtra) * item.quantity);
    await _client.from('order_lines').update({
      'unit_price': price,
      'line_total': lineTotal,
    }).eq('id', lineId);
    await _recalculateOpenOrder(orderId);
  }

  /// Cancels one item on an open order.
  /// [keepCharge] leaves a served item on the bill.
  Future<void> cancelLine({
    required String orderId,
    required String lineId,
    bool keepCharge = false,
  }) async {
    final order = await _requireOpenOrder(orderId);
    final item = _lineById(order, lineId);
    if (item.isCancelled) return;

    if (item.isServed && keepCharge) {
      return;
    }

    try {
      await _client
          .from('order_lines')
          .update({'status': 'cancelled'})
          .eq('id', lineId);
    } on PostgrestException catch (error) {
      if (_isMissingModificationColumns(error)) _throwModificationSchemaError();
      rethrow;
    }
    await _recalculateOpenOrder(orderId);

    final updated = await getOrderById(orderId);
    if (updated != null && updated.billableItems.isEmpty) {
      await cancelOrder(orderId);
    }
  }

  Future<List<String>> addItemsToOrder({
    required String orderId,
    required List<CartItem> items,
  }) async {
    if (items.isEmpty) {
      throw StateError('Add at least one item.');
    }
    final order = await _requireOpenOrder(orderId);
    final tenantId = await _tenantId();
    var nextSort = 0;
    for (final item in order.items) {
      if (item.sortOrder >= nextSort) nextSort = item.sortOrder + 1;
    }

    final postLines = expandCartItemsForPosting(items);
    final linePayload = <Map<String, dynamic>>[];
    for (var index = 0; index < postLines.length; index++) {
      final line = postLines[index];
      linePayload.add({
        'tenant_id': tenantId,
        'order_id': orderId,
        'menu_item_id': line.menuItemId,
        'name': line.name,
        'qty': line.quantity,
        'unit_price': _roundMoney(line.unitPrice),
        'line_total': _roundMoney(line.lineTotal),
        'sort_order': nextSort + index,
        'status': 'sent',
      });
    }

    List<dynamic> insertedLines;
    try {
      insertedLines = await _client
          .from('order_lines')
          .insert(linePayload)
          .select('id, sort_order');
    } on PostgrestException catch (error) {
      if (!_isMissingModificationColumns(error)) rethrow;
      final legacyPayload = [
        for (final row in linePayload)
          Map<String, dynamic>.from(row)..remove('status'),
      ];
      insertedLines = await _client
          .from('order_lines')
          .insert(legacyPayload)
          .select('id, sort_order');
    }

    final lineIdsBySort = <int, String>{};
    final newLineIds = <String>[];
    for (final row in insertedLines) {
      final map = row as Map<String, dynamic>;
      final sort = _toInt(map['sort_order']) ?? 0;
      final id = map['id']?.toString();
      if (id != null) {
        lineIdsBySort[sort] = id;
        newLineIds.add(id);
      }
    }

    final addonPayload = <Map<String, dynamic>>[];
    for (var index = 0; index < postLines.length; index++) {
      final lineId = lineIdsBySort[nextSort + index];
      if (lineId == null) continue;
      for (final addon in postLines[index].addOns) {
        if (addon.quantity < 1) continue;
        addonPayload.add({
          'tenant_id': tenantId,
          'order_line_id': lineId,
          'menu_item_id': addon.productId,
          'name': addon.quantity > 1
              ? '${addon.name} ×${addon.quantity}'
              : addon.name,
          'price': addon.price,
        });
      }
    }
    if (addonPayload.isNotEmpty) {
      await _client.from('order_line_addons').insert(addonPayload);
    }

    await _setKitchenDone(orderId, false);
    await _recalculateOpenOrder(orderId);
    return newLineIds;
  }

  Future<void> _setKitchenDone(String orderId, bool value) async {
    try {
      await _client
          .from('orders')
          .update({'kitchen_done': value})
          .eq('id', orderId);
    } on PostgrestException catch (error) {
      if (!_isMissingModificationColumns(error)) rethrow;
    }
  }

  Future<void> cancelOpenOrder(String orderId) async {
    try {
      await _cancelOpenOrder(orderId);
    } on PostgrestException catch (error) {
      if (!_isMissingModificationColumns(error)) rethrow;
      await cancelOrder(orderId);
    }
  }

  Future<void> _cancelOpenOrder(String orderId) async {
    final order = await _requireOpenOrder(orderId);
    final servedCharge = order.billableItems.any((item) => item.isServed);
    if (!servedCharge) {
      for (final item in order.items) {
        if (item.id.isEmpty || item.isCancelled) continue;
        await _client
            .from('order_lines')
            .update({'status': 'cancelled'})
            .eq('id', item.id);
      }
      await cancelOrder(orderId);
      return;
    }

    for (final item in order.items) {
      if (item.id.isEmpty || !item.isSent) continue;
      await _client
          .from('order_lines')
          .update({'status': 'cancelled'})
          .eq('id', item.id);
    }
    await _recalculateOpenOrder(orderId);
  }

  Future<OrderModel> _requireOpenOrder(String orderId) async {
    final order = await getOrderById(orderId);
    if (order == null) {
      throw StateError('Order not found.');
    }
    if (!order.isOpen) {
      throw StateError('Only orders that are still open can be changed.');
    }
    if (order.items.any((item) => item.id.isEmpty)) {
      throw StateError(
        'Run db/migrations/add_order_modification.sql in Supabase before changing orders.',
      );
    }
    return order;
  }

  OrderLineItemModel _lineById(OrderModel order, String lineId) {
    for (final item in order.items) {
      if (item.id == lineId) return item;
    }
    throw StateError('Order item not found.');
  }

  Future<void> _recalculateOpenOrder(String orderId) async {
    final order = await getOrderById(orderId);
    if (order == null || !order.isOpen) return;

    final subtotal = _roundMoney(
      order.billableItems.fold(0.0, (sum, item) => sum + item.computedLineTotal),
    );
    final discount = _roundMoney(order.discountAmount.clamp(0, subtotal));
    final total = _roundMoney(subtotal - discount);

    final payload = <String, dynamic>{
      'subtotal_amount': subtotal,
      'discount_amount': discount,
      'total_amount': total,
    };
    try {
      await _client.from('orders').update(payload).eq('id', orderId);
    } on PostgrestException catch (error) {
      if (!_isMissingDiscountColumns(error)) rethrow;
      await _client
          .from('orders')
          .update({'total_amount': total})
          .eq('id', orderId);
    }

    final tenantId = await _tenantId();
    try {
      final existing = await _client
          .from('journal_entries')
          .select('id')
          .eq('tenant_id', tenantId)
          .eq('source', 'sale')
          .eq('source_ref', order.orderNumber);
      for (final row in existing as List) {
        final id = (row as Map)['id']?.toString();
        if (id != null && id.isNotEmpty) {
          await _glAccountsService.deleteSaleJournal(id);
        }
      }
      if (total > 0) {
        await _glAccountsService.postSaleJournalForOrder(
          tenantId: tenantId,
          orderId: orderId,
          orderNumber: order.orderNumber,
          totalAmount: total,
          subtotalAmount: subtotal,
          discountAmount: discount,
          clientName: order.reference,
          entryDate: DateTime.now(),
          createdBy: _client.auth.currentUser?.id,
        );
      }
    } catch (_) {
      // The order totals are saved even if the journal cannot be refreshed.
    }
  }

  Future<void> cancelOrder(String orderId) async {
    await _client
        .from('orders')
        .update({'status': 'cancelled'})
        .eq('id', orderId)
        .neq('status', 'cancelled');
  }

  /// Deletes a pending order only (`status = new`).
  Future<void> deletePendingOrder(String orderId) async {
    final existing = await _client
        .from('orders')
        .select('id, status')
        .eq('id', orderId)
        .maybeSingle();

    if (existing == null || existing['status'] != 'new') {
      throw StateError('Only new orders can be deleted.');
    }

    await _deleteOrderCascade(orderId);
  }

  Future<void> _deleteOrderCascade(String orderId) async {
    final lines = await _client
        .from('order_lines')
        .select('id')
        .eq('order_id', orderId);

    final lineIds = (lines as List)
        .map((row) => (row as Map)['id']?.toString())
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();

    if (lineIds.isNotEmpty) {
      await _client
          .from('order_line_addons')
          .delete()
          .inFilter('order_line_id', lineIds);
      await _client.from('order_lines').delete().eq('order_id', orderId);
    }

    await _client.from('orders').delete().eq('id', orderId);
  }

  void subscribeToKitchenOrders({
    required KitchenOrderChanged onChanged,
    required KitchenOrderRemoved onRemoved,
  }) {
    unsubscribeFromKitchenOrders();

    () async {
      final tenantId = await _tenantId();
      final channelName = 'kitchen_orders_${tenantId.replaceAll('-', '_')}';
      _kitchenOrdersChannel = _client.channel(channelName);

      final tenantFilter = PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'tenant_id',
        value: tenantId,
      );

      void handleUpsert(PostgresChangePayload payload) {
        () async {
          final order = await _hydrateOrder(payload.newRecord);
          if (order == null) return;

          if (order.isClosed || order.kitchenDone) {
            onRemoved(order.id);
            return;
          }

          if (_isWithinKitchenWindow(order)) {
            onChanged(order);
          }
        }();
      }

      _kitchenOrdersChannel!
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'orders',
            filter: tenantFilter,
            callback: handleUpsert,
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'orders',
            filter: tenantFilter,
            callback: handleUpsert,
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.delete,
            schema: 'public',
            table: 'orders',
            filter: tenantFilter,
            callback: (payload) {
              final id = payload.oldRecord['id']?.toString();
              if (id != null && id.isNotEmpty) onRemoved(id);
            },
          )
          .subscribe();
    }();
  }

  void unsubscribeFromKitchenOrders() {
    final channel = _kitchenOrdersChannel;
    if (channel == null) return;

    _client.removeChannel(channel);
    _kitchenOrdersChannel = null;
  }

  Future<OrderModel?> _hydrateOrder(Map<String, dynamic> record) async {
    if (record.isEmpty) return null;

    final id = record['id']?.toString();
    if (id == null || id.isEmpty) return null;

    if (record['order_lines'] is List) {
      try {
        return OrderModel.fromJson(record);
      } catch (_) {
        // Fall through to a full fetch with nested lines.
      }
    }

    return getOrderById(id);
  }

  List<OrderModel> _mapOrders(dynamic response) {
    final orders = <OrderModel>[];
    if (response is! List) return orders;

    for (final item in response) {
      if (item is! Map) continue;
      try {
        orders.add(
          OrderModel.fromJson(Map<String, dynamic>.from(item)),
        );
      } catch (_) {
        continue;
      }
    }
    return orders;
  }

  bool _isWithinKitchenWindow(OrderModel order) {
    final createdAt = order.createdAt;
    if (createdAt == null) return true;

    final cutoff = DateTime.now().subtract(_kitchenWindow);
    return !createdAt.isBefore(cutoff);
  }

  bool _isUniqueViolation(PostgrestException error) {
    return error.code == '23505' ||
        error.code == '409' ||
        error.message.toLowerCase().contains('duplicate');
  }

  String? _composeNotes(String? orderNotes, List<CartItem> items) {
    final parts = <String>[];
    final trimmed = orderNotes?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      parts.add(trimmed);
    }

    final bolNotes = bolSummariesForNotes(items);
    if (bolNotes.isNotEmpty) {
      parts.add(bolNotes.join('\n'));
    }

    final itemNotes = _notesFromItems(items);
    if (itemNotes != null) {
      parts.add(itemNotes);
    }
    if (parts.isEmpty) return null;
    return parts.join('\n');
  }

  String? _notesFromItems(List<CartItem> items) {
    final notes = <String>[];
    for (final item in items) {
      if (item.isBolBundle) continue;
      final note = item.specialInstructions.trim();
      if (note.isEmpty) continue;
      notes.add('${item.productName}: $note');
    }
    if (notes.isEmpty) return null;
    return notes.join('\n');
  }

  String _formatDate(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  String _formatTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final second = value.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second';
  }

  int _parseSequential(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final match = RegExp(r'(\d+)$').firstMatch(value.toString().trim());
    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }

  int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  double _calculateTotal(List<CartItem> items) {
    return items.fold(0.0, (sum, item) => sum + item.lineTotal);
  }

  double _roundMoney(double value) =>
      double.parse(value.toStringAsFixed(2));

  String _formatError(Object error) {
    if (error is StateError) return error.message;
    if (error is PostgrestException) {
      final details = error.details?.toString();
      if (details != null && details.isNotEmpty) {
        return '${error.message} ($details)';
      }
      return error.message;
    }
    if (error is AuthException) return error.message;
    return error.toString();
  }
}
