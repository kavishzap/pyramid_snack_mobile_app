import 'package:equatable/equatable.dart';

class OrderLineItemModel extends Equatable {
  const OrderLineItemModel({
    required this.productName,
    required this.price,
    required this.quantity,
    required this.category,
    this.id = '',
    this.status = 'sent',
    this.specialInstructions = '',
    this.lineTotal,
    this.addOns = const [],
    this.sortOrder = 0,
  });

  final String id;
  final String status;
  final String productName;
  final double price;
  final int quantity;
  final String category;
  final String specialInstructions;
  final double? lineTotal;
  final List<OrderAddOnLineModel> addOns;
  final int sortOrder;

  factory OrderLineItemModel.fromJson(Map<String, dynamic> json) {
    final addOnsRaw = json['order_line_addons'] ?? json['add_ons'];
    final addOns = addOnsRaw is List
        ? addOnsRaw
            .whereType<Map>()
            .map(
              (item) => OrderAddOnLineModel.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : <OrderAddOnLineModel>[];

    return OrderLineItemModel(
      id: json['id']?.toString() ?? '',
      status: _parseStatus(json['status']),
      productName: json['product_name'] as String? ??
          json['name'] as String? ??
          'Unknown item',
      price: _toDouble(json['unit_price'] ?? json['price']),
      quantity: _toInt(json['qty'] ?? json['quantity']) ?? 1,
      category: json['category'] as String? ?? '',
      specialInstructions: json['special_instructions'] as String? ?? '',
      lineTotal:
          json['line_total'] != null ? _toDouble(json['line_total']) : null,
      addOns: addOns,
      sortOrder: _toInt(json['sort_order']) ?? 0,
    );
  }

  /// Add-on cost for one serving of this item.
  double get addOnUnitExtra => addOns.fold(
        0.0,
        (sum, addon) => sum + addon.unitPrice * addon.servingsPerItem,
      );

  /// Food price only. Older orders stored the food price with add-ons
  /// already added into `unit_price`.
  double get foodUnitPrice {
    if (!hasAddOns || addOnUnitExtra <= 0) return price;

    final storedLine = lineTotal;
    final unitPriceIncludesAddOns = storedLine != null &&
        (storedLine - price * quantity).abs() < 0.05 &&
        price + 0.001 >= addOnUnitExtra;
    if (!unitPriceIncludesAddOns) return price;

    final foodPrice = price - addOnUnitExtra;
    return foodPrice < 0 ? 0 : foodPrice;
  }

  double get baseTotal => foodUnitPrice * quantity;

  double addOnExtra(OrderAddOnLineModel addon) => addon.extraTotal(quantity);

  double get addOnsExtra =>
      addOns.fold(0.0, (sum, addon) => sum + addOnExtra(addon));

  double get computedLineTotal {
    if (lineTotal != null) return lineTotal!;
    return baseTotal + addOnsExtra;
  }

  /// Price of one unit, including that unit's add-ons.
  /// The last unit takes any rounding remainder so the units add up
  /// to [computedLineTotal].
  double splitUnitTotal(int unitIndex) {
    final qty = quantity < 1 ? 1 : quantity;
    final line = double.parse(computedLineTotal.toStringAsFixed(2));
    final unit = double.parse((line / qty).toStringAsFixed(2));
    if (unitIndex >= qty - 1) {
      return double.parse((line - unit * (qty - 1)).toStringAsFixed(2));
    }
    return unit;
  }

  OrderLineItemModel forSplitQuantity(int selectedQuantity, double selectedTotal) {
    return OrderLineItemModel(
      id: id,
      status: status,
      productName: productName,
      price: foodUnitPrice,
      quantity: selectedQuantity,
      category: category,
      specialInstructions: specialInstructions,
      lineTotal: selectedTotal,
      addOns: addOns,
      sortOrder: sortOrder,
    );
  }

  bool get hasAddOns => addOns.isNotEmpty;
  bool get isCancelled => status == 'cancelled';
  bool get isServed => status == 'served';
  bool get isSent => !isCancelled && !isServed;
  bool get canChangeQuantity => isSent;

  static String _parseStatus(dynamic value) {
    final status = value?.toString().trim().toLowerCase();
    if (status == 'served' || status == 'cancelled') return status!;
    return 'sent';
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

  @override
  List<Object?> get props => [
      id,
      status,
      productName,
      price,
        quantity,
        category,
        specialInstructions,
        lineTotal,
        addOns,
        sortOrder,
      ];
}

class OrderAddOnLineModel extends Equatable {
  const OrderAddOnLineModel({
    required this.name,
    required this.price,
    required this.quantity,
  });

  final String name;
  final double price;
  final int quantity;

  static final _qtySuffix = RegExp(
    r'^(.*?)\s*×\s*(\d+)\s*$',
  );
  static final _legacySuffix = RegExp(
    r'^(.*?)\s*x\s*(\d+)\s*$',
    caseSensitive: false,
  );

  String get displayName {
    final unicode = _qtySuffix.firstMatch(name.trim());
    if (unicode != null) return unicode.group(1)!.trim();
    final legacy = _legacySuffix.firstMatch(name.trim());
    if (legacy != null) return legacy.group(1)!.trim();
    return name.trim();
  }

  int get servingsPerItem {
    final unicode = _qtySuffix.firstMatch(name.trim());
    if (unicode != null) {
      return int.tryParse(unicode.group(2) ?? '') ?? 1;
    }
    return quantity < 1 ? 1 : quantity;
  }

  double get unitPrice => price;

  int totalServings(int itemQuantity) => servingsPerItem * itemQuantity;

  double extraTotal(int itemQuantity) =>
      unitPrice * totalServings(itemQuantity);

  factory OrderAddOnLineModel.fromJson(Map<String, dynamic> json) {
    return OrderAddOnLineModel(
      name: json['name'] as String? ?? 'Add-on',
      price: OrderLineItemModel._toDouble(json['price']),
      quantity: OrderLineItemModel._toInt(json['quantity']) ?? 1,
    );
  }

  @override
  List<Object?> get props => [name, price, quantity];
}
