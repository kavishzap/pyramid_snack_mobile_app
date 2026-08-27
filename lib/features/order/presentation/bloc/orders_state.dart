import 'package:equatable/equatable.dart';

import '../../data/models/order_model.dart';

enum OrdersStatus { initial, loading, loaded, error }

class OrdersState extends Equatable {
  const OrdersState({
    this.status = OrdersStatus.initial,
    this.orders = const [],
    this.tableFilter = '',
    this.nameFilter = '',
    this.errorMessage,
  });

  final OrdersStatus status;
  final List<OrderModel> orders;
  final String tableFilter;
  final String nameFilter;
  final String? errorMessage;

  bool get hasActiveFilters =>
      tableFilter.trim().isNotEmpty || nameFilter.trim().isNotEmpty;

  static const recentWindow = Duration(hours: 36);

  bool _isRecent(OrderModel order) {
    final created = order.createdAt ?? order.orderDate;
    if (created == null) return true;
    final cutoff = DateTime.now().subtract(recentWindow);
    return !created.toLocal().isBefore(cutoff);
  }

  List<OrderModel> get filteredOrders {
    var result = orders;

    final table = tableFilter.trim().toLowerCase();
    if (table.isNotEmpty) {
      result = result
          .where((order) => order.table.trim().toLowerCase().contains(table))
          .toList();
    }

    final name = nameFilter.trim().toLowerCase();
    if (name.isNotEmpty) {
      result = result
          .where((order) => order.reference.trim().toLowerCase().contains(name))
          .toList();
    }

    return result;
  }

  List<OrderModel> get recentOrders => orders.where(_isRecent).toList();

  List<OrderModel> get billableOrders =>
      recentOrders.where((order) => order.isBillable).toList();

  OrdersState copyWith({
    OrdersStatus? status,
    List<OrderModel>? orders,
    String? tableFilter,
    String? nameFilter,
    String? errorMessage,
    bool clearError = false,
    bool clearFilters = false,
  }) {
    return OrdersState(
      status: status ?? this.status,
      orders: orders ?? this.orders,
      tableFilter: clearFilters ? '' : tableFilter ?? this.tableFilter,
      nameFilter: clearFilters ? '' : nameFilter ?? this.nameFilter,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        orders,
        tableFilter,
        nameFilter,
        errorMessage,
      ];
}
