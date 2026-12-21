import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'order_line_item_model.dart';

class OrderModel extends Equatable {
  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.orderDate,
    required this.createdAt,
    required this.table,
    required this.reference,
    required this.orderTotal,
    required this.statusValue,
    required this.items,
    this.diningTableId,
    this.orderProfit = 0,
    this.subtotalAmount,
    this.discount,
    this.day,
    this.night,
    this.notes,
    this.kitchenDone = false,
  });

  final String id;
  final String orderNumber;
  final DateTime? orderDate;
  final DateTime? createdAt;
  final String table;
  final String reference;
  final double orderTotal;
  final double orderProfit;
  final double? subtotalAmount;
  final String statusValue;
  final List<OrderLineItemModel> items;
  final String? diningTableId;
  final double? discount;
  final bool? day;
  final bool? night;
  final String? notes;
  final bool kitchenDone;

  bool get status => statusValue == 'completed';
  bool get isCompleted => status;
  bool get isOpen => statusValue == 'new';
  bool get isCancelled => statusValue == 'cancelled';
  bool get isClosed => isCompleted || isCancelled;
  bool get canDelete => isOpen;
  bool get canModify => isOpen;
  bool get canCancel => !isCancelled;
  bool get isBillable => !isCancelled;

  List<OrderLineItemModel> get billableItems =>
      items.where((item) => !item.isCancelled).toList();

  List<OrderLineItemModel> get kitchenItems =>
      items.where((item) => item.isSent).toList();

  double get discountAmount => discount ?? 0;

  double get subtotal =>
      subtotalAmount ??
      (discountAmount > 0 ? orderTotal + discountAmount : orderTotal);

  OrderModel copyWith({String? statusValue}) {
    return OrderModel(
      id: id,
      orderNumber: orderNumber,
      orderDate: orderDate,
      createdAt: createdAt,
      table: table,
      reference: reference,
      orderTotal: orderTotal,
      statusValue: statusValue ?? this.statusValue,
      items: items,
      diningTableId: diningTableId,
      orderProfit: orderProfit,
      subtotalAmount: subtotalAmount,
      discount: discount,
      day: day,
      night: night,
      notes: notes,
      kitchenDone: kitchenDone,
    );
  }

  String get statusLabel {
    switch (statusValue) {
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'New';
    }
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final items = _parseItems(json)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final sequential = _parseSequentialNumber(json['order_number']);
    final storedNumber = json['order_number']?.toString().trim() ?? '';
    final displayNumber = storedNumber.toUpperCase().startsWith('ORD')
        ? storedNumber
        : sequential > 0
            ? 'ORD-$sequential'
            : storedNumber.isNotEmpty
                ? storedNumber
                : 'ORD';

    return OrderModel(
      id: json['id']?.toString() ?? '',
      orderNumber: displayNumber,
      orderDate: _parseDate(json['order_date']),
      createdAt: _parseDateTime(json['created_at']),
      table: _parseTable(json),
      reference: json['client_name'] as String? ??
          json['reference'] as String? ??
          '',
      orderTotal: _toDouble(json['total_amount'] ?? json['order_total']),
      orderProfit: _toDouble(json['order_profit']),
      statusValue: _parseStatusValue(json['status']),
      items: items,
      diningTableId: json['dining_table_id']?.toString(),
      subtotalAmount: json['subtotal_amount'] != null
          ? _toDouble(json['subtotal_amount'])
          : null,
      discount: json['discount_amount'] != null
          ? _toDouble(json['discount_amount'])
          : json['discount'] != null
              ? _toDouble(json['discount'])
              : null,
      day: json['day'] as bool?,
      night: json['night'] as bool?,
      notes: json['notes'] as String?,
      kitchenDone: json['kitchen_done'] == true,
    );
  }

  static List<OrderLineItemModel> _parseItems(Map<String, dynamic> json) {
    final nested = json['order_lines'];
    if (nested is List) {
      return nested
          .whereType<Map>()
          .map(
            (item) => OrderLineItemModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    }

    final itemsRaw = json['order_items'];
    if (itemsRaw is String && itemsRaw.isNotEmpty) {
      final decoded = jsonDecode(itemsRaw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (item) => OrderLineItemModel.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList();
      }
    } else if (itemsRaw is List) {
      return itemsRaw
          .whereType<Map>()
          .map(
            (item) => OrderLineItemModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    }

    return <OrderLineItemModel>[];
  }

  static String _parseTable(Map<String, dynamic> json) {
    final tableNumber = json['table_number'];
    if (tableNumber != null) {
      return tableNumber.toString();
    }
    return json['table'] as String? ?? '';
  }

  static String _parseStatusValue(dynamic value) {
    if (value is bool) return value ? 'completed' : 'new';
    final status = value?.toString().toLowerCase().trim();
    if (status == 'completed' || status == 'cancelled' || status == 'new') {
      return status!;
    }
    return 'new';
  }

  static int _parseSequentialNumber(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final match = RegExp(r'(\d+)$').firstMatch(value.toString().trim());
    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  @override
  List<Object?> get props => [
        id,
        orderNumber,
        orderDate,
        createdAt,
        table,
        reference,
        orderTotal,
        orderProfit,
        statusValue,
        items,
        diningTableId,
        discount,
        day,
        night,
        notes,
        kitchenDone,
      ];
}
