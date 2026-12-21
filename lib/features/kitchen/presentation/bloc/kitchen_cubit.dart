import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../order/data/models/order_model.dart';
import '../../../order/data/repositories/order_repository.dart';
import 'kitchen_state.dart';

class KitchenCubit extends Cubit<KitchenState> {
  KitchenCubit({required OrderRepository repository})
      : _repository = repository,
        super(const KitchenState());

  final OrderRepository _repository;
  bool _isWatching = false;

  Future<void> startWatching() async {
    if (!_isWatching) {
      _isWatching = true;
      _repository.subscribeToKitchenOrders(
        onChanged: _upsertOrder,
        onRemoved: _removeOrder,
      );
    }

    await loadPendingOrders();
  }

  void stopWatching() {
    if (!_isWatching) return;

    _isWatching = false;
    _repository.unsubscribeFromKitchenOrders();
  }

  Future<void> loadPendingOrders() async {
    emit(state.copyWith(status: KitchenStatus.loading, clearError: true));

    try {
      final orders = await _repository.getPendingOrders();
      emit(
        state.copyWith(
          status: KitchenStatus.loaded,
          orders: orders,
          clearError: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: KitchenStatus.error,
          errorMessage: 'Could not load kitchen orders. Please try again.',
        ),
      );
    }
  }

  Future<void> completeOrder(String orderId) async {
    emit(state.copyWith(
      completingOrderId: orderId,
      clearError: true,
    ));

    final currentOrders = state.orders;

    try {
      await _repository.markKitchenDone(orderId);

      final updated =
          currentOrders.where((item) => item.id != orderId).toList();
      emit(
        state.copyWith(
          orders: updated,
          clearCompletingOrderId: true,
          clearError: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          clearCompletingOrderId: true,
          errorMessage: 'Could not complete order. Please try again.',
        ),
      );
    }
  }

  void _upsertOrder(OrderModel order) {
    if (state.status != KitchenStatus.loaded &&
        state.status != KitchenStatus.error) {
      return;
    }

    final orders = [
      ...state.orders.where((existing) => existing.id != order.id),
      order,
    ]..sort((a, b) {
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });

    emit(
      state.copyWith(
        status: KitchenStatus.loaded,
        orders: orders,
        clearError: true,
      ),
    );
  }

  void _removeOrder(String orderId) {
    final orders =
        state.orders.where((order) => order.id != orderId).toList();
    if (orders.length == state.orders.length) return;

    emit(
      state.copyWith(
        orders: orders,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> close() {
    stopWatching();
    return super.close();
  }
}
