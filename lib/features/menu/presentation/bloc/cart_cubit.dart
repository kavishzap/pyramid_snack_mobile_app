import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/cart_addon_model.dart';
import '../../data/models/cart_bol_selection.dart';

class CartItem extends Equatable {
  const CartItem({
    required this.productId,
    required this.productName,
    required this.price,
    required this.quantity,
    required this.category,
    this.manufacturingPrice,
    this.specialInstructions = '',
    this.image,
    this.addOns = const [],
    this.bolSelections = const [],
    this.isBolBundleItem = false,
  });

  final String productId;
  final String productName;
  final double price;
  final double? manufacturingPrice;
  final int quantity;
  final String category;
  final String specialInstructions;
  final String? image;
  final List<CartAddOn> addOns;
  final List<CartBolSelection>? bolSelections;
  final bool isBolBundleItem;

  List<CartBolSelection> get bolSelectionLines => bolSelections ?? const [];

  bool get isBolBundle => isBolBundleItem || bolSelectionLines.isNotEmpty;

  double get addOnsTotal =>
      addOns.fold(0.0, (sum, addon) => sum + addon.lineTotal);

  double get unitTotal => price + addOnsTotal;

  double get lineTotal => unitTotal * quantity;

  double get lineProfit {
    final baseCost = manufacturingPrice ?? 0;
    final addOnCost = addOns.fold(
      0.0,
      (sum, addon) => sum + (addon.manufacturingPrice ?? 0) * addon.quantity,
    );
    return lineTotal - ((baseCost + addOnCost) * quantity);
  }

  String get cartKey {
    if (isBolBundle) {
      final selectionKey = bolSelectionLines
          .map((selection) => '${selection.productId}:${selection.quantity}')
          .join('|');
      return 'bol|$productName|$selectionKey';
    }

    final addonKey =
        addOns.map((a) => '${a.productId}:${a.quantity}').join('|');
    return '$productId|$specialInstructions|$addonKey';
  }

  CartItem copyWith({
    int? quantity,
    String? specialInstructions,
    List<CartAddOn>? addOns,
    List<CartBolSelection>? bolSelections,
    bool? isBolBundleItem,
  }) {
    return CartItem(
      productId: productId,
      productName: productName,
      price: price,
      manufacturingPrice: manufacturingPrice,
      quantity: quantity ?? this.quantity,
      category: category,
      specialInstructions: specialInstructions ?? this.specialInstructions,
      image: image,
      addOns: addOns ?? this.addOns,
      bolSelections: bolSelections ?? this.bolSelections ?? const [],
      isBolBundleItem: isBolBundleItem ?? this.isBolBundleItem,
    );
  }

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'product_name': productName,
        'price': price,
        'manufacturing_price': manufacturingPrice,
        'quantity': quantity,
        'category': category,
        'special_instructions': specialInstructions,
        'image': image,
        'add_ons': addOns.map((addon) => addon.toJson()).toList(),
        'bol_selections': bolSelectionLines
            .map(
              (selection) => {
                'product_id': selection.productId,
                'product_name': selection.productName,
                'price': selection.price,
                'quantity': selection.quantity,
              },
            )
            .toList(),
        'line_total': lineTotal,
      };

  @override
  List<Object?> get props => [
        productId,
        productName,
        price,
        manufacturingPrice,
        quantity,
        category,
        specialInstructions,
        image,
        addOns,
        bolSelections,
        isBolBundleItem,
      ];
}

class CartState extends Equatable {
  const CartState({
    this.items = const [],
    this.tableNumber = '',
    this.diningTableId,
    this.customerName = '',
    this.notes = '',
    this.discountAmount = 0,
    this.isSubmitting = false,
    this.submitError,
    this.editingOrderId,
    this.editingOrderNumber,
  });

  final List<CartItem> items;
  final String tableNumber;
  final String? diningTableId;
  final String customerName;
  final String notes;
  final double discountAmount;
  final bool isSubmitting;
  final String? submitError;
  final String? editingOrderId;
  final String? editingOrderNumber;

  bool get isEditingOrder =>
      editingOrderId != null && editingOrderId!.isNotEmpty;

  int get totalItems =>
      items.fold(0, (total, item) => total + item.quantity);

  double get subtotal =>
      items.fold(0.0, (total, item) => total + item.lineTotal);

  double get total =>
      _roundMoney((subtotal - discountAmount).clamp(0, double.infinity));

  bool get hasValidDiscount =>
      discountAmount >= 0 && discountAmount <= subtotal + 0.009;

  bool get canSubmit =>
      items.isNotEmpty &&
      tableNumber.trim().isNotEmpty &&
      customerName.trim().isNotEmpty &&
      hasValidDiscount;

  CartState copyWith({
    List<CartItem>? items,
    String? tableNumber,
    String? diningTableId,
    bool clearDiningTableId = false,
    String? customerName,
    String? notes,
    double? discountAmount,
    bool? isSubmitting,
    String? submitError,
    bool clearSubmitError = false,
    String? editingOrderId,
    String? editingOrderNumber,
    bool clearEditingOrder = false,
  }) {
    return CartState(
      items: items ?? this.items,
      tableNumber: tableNumber ?? this.tableNumber,
      diningTableId:
          clearDiningTableId ? null : diningTableId ?? this.diningTableId,
      customerName: customerName ?? this.customerName,
      notes: notes ?? this.notes,
      discountAmount: discountAmount ?? this.discountAmount,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submitError: clearSubmitError ? null : submitError ?? this.submitError,
      editingOrderId:
          clearEditingOrder ? null : editingOrderId ?? this.editingOrderId,
      editingOrderNumber: clearEditingOrder
          ? null
          : editingOrderNumber ?? this.editingOrderNumber,
    );
  }

  @override
  List<Object?> get props => [
        items,
        tableNumber,
        diningTableId,
        customerName,
        notes,
        discountAmount,
        isSubmitting,
        submitError,
        editingOrderId,
        editingOrderNumber,
      ];
}

class CartCubit extends Cubit<CartState> {
  CartCubit() : super(const CartState());

  void addItem(CartItem item) {
    final existingIndex = state.items.indexWhere(
      (cartItem) => cartItem.cartKey == item.cartKey,
    );

    if (existingIndex >= 0) {
      final updated = List<CartItem>.from(state.items);
      final existing = updated[existingIndex];
      updated[existingIndex] = existing.copyWith(
        quantity: existing.quantity + item.quantity,
        bolSelections: item.bolSelectionLines.isNotEmpty
            ? item.bolSelectionLines
            : existing.bolSelectionLines,
        isBolBundleItem: item.isBolBundleItem || existing.isBolBundleItem,
      );
      emit(state.copyWith(items: updated, clearSubmitError: true));
      return;
    }

    emit(state.copyWith(
      items: [...state.items, item],
      clearSubmitError: true,
    ));
  }

  void removeItem(int index) {
    if (index < 0 || index >= state.items.length) return;
    final updated = List<CartItem>.from(state.items)..removeAt(index);
    emit(state.copyWith(items: updated));
  }

  void updateQuantity(int index, int quantity) {
    if (index < 0 || index >= state.items.length || quantity < 1) return;
    final updated = List<CartItem>.from(state.items);
    updated[index] = updated[index].copyWith(quantity: quantity);
    emit(state.copyWith(items: updated));
  }

  void updateTableNumber(String value) {
    emit(state.copyWith(tableNumber: value, clearSubmitError: true));
  }

  void selectDiningTable({
    required String tableNumber,
    String? diningTableId,
  }) {
    emit(
      state.copyWith(
        tableNumber: tableNumber,
        diningTableId: diningTableId,
        clearDiningTableId: diningTableId == null || diningTableId.isEmpty,
        clearSubmitError: true,
      ),
    );
  }

  void updateCustomerName(String value) {
    emit(state.copyWith(customerName: value, clearSubmitError: true));
  }

  void updateNotes(String value) {
    emit(state.copyWith(notes: value, clearSubmitError: true));
  }

  void updateDiscountAmount(double value) {
    emit(
      state.copyWith(
        discountAmount: _roundMoney(value.clamp(0, double.infinity)),
        clearSubmitError: true,
      ),
    );
  }

  void setSubmitting(bool value) {
    emit(state.copyWith(isSubmitting: value));
  }

  void setSubmitError(String? message) {
    emit(state.copyWith(submitError: message));
  }

  void beginAddingToOrder({
    required String orderId,
    required String orderNumber,
    required String tableNumber,
    required String customerName,
    String? diningTableId,
  }) {
    emit(
      CartState(
        tableNumber: tableNumber,
        diningTableId: diningTableId,
        customerName: customerName,
        editingOrderId: orderId,
        editingOrderNumber: orderNumber,
      ),
    );
  }

  void clearCart() {
    emit(const CartState());
  }
}

double _roundMoney(double value) =>
    double.parse(value.toStringAsFixed(2));
