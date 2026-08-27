import 'package:equatable/equatable.dart';

import '../../../order/data/models/order_model.dart';

enum KitchenStatus { initial, loading, loaded, error }

class KitchenState extends Equatable {
  const KitchenState({
    this.status = KitchenStatus.initial,
    this.orders = const [],
    this.completingOrderId,
    this.errorMessage,
  });

  final KitchenStatus status;
  final List<OrderModel> orders;
  final String? completingOrderId;
  final String? errorMessage;

  KitchenState copyWith({
    KitchenStatus? status,
    List<OrderModel>? orders,
    String? completingOrderId,
    bool clearCompletingOrderId = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return KitchenState(
      status: status ?? this.status,
      orders: orders ?? this.orders,
      completingOrderId:
          clearCompletingOrderId ? null : completingOrderId ?? this.completingOrderId,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, orders, completingOrderId, errorMessage];
}
