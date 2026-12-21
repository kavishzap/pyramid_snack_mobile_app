import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../menu/presentation/widgets/menu_empty_state.dart';
import '../../../menu/presentation/widgets/menu_shimmer.dart';
import '../../../order/data/models/order_model.dart';
import '../bloc/kitchen_cubit.dart';
import '../bloc/kitchen_state.dart';
import '../widgets/kitchen_order_card.dart';

class KitchenPage extends StatefulWidget {
  const KitchenPage({super.key});

  @override
  State<KitchenPage> createState() => _KitchenPageState();
}

class _KitchenPageState extends State<KitchenPage> {
  @override
  void initState() {
    super.initState();
    context.read<KitchenCubit>().startWatching();
  }

  @override
  void dispose() {
    context.read<KitchenCubit>().stopWatching();
    super.dispose();
  }

  Future<void> _confirmAndComplete(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Kitchen done?'),
          content: Text(
            'Mark ${order.orderNumber} as served and remove it from the kitchen list? The bill stays open.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Complete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    context.read<KitchenCubit>().completeOrder(order.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Kitchen App'),
        actions: [
          IconButton(
            onPressed: () => context.read<KitchenCubit>().loadPendingOrders(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: BlocConsumer<KitchenCubit, KitchenState>(
        listenWhen: (previous, current) =>
            current.errorMessage != null &&
            current.errorMessage != previous.errorMessage,
        listener: (context, state) {
          if (state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.errorMessage!)),
            );
          }
        },
        builder: (context, state) {
          if (state.status == KitchenStatus.loading) {
            return const MenuShimmer();
          }

          if (state.status == KitchenStatus.error && state.orders.isEmpty) {
            return MenuEmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load orders',
              message: state.errorMessage ?? 'Please try again.',
              actionLabel: 'Retry',
              onAction: () => context.read<KitchenCubit>().startWatching(),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Pending orders • ${state.orders.length}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ),
              Expanded(
                child: state.orders.isEmpty
                    ? const MenuEmptyState(
                        icon: Icons.soup_kitchen_rounded,
                        title: 'Kitchen is clear',
                        message: 'No pending orders right now.',
                      )
                    : RefreshIndicator(
                        onRefresh: () =>
                            context.read<KitchenCubit>().loadPendingOrders(),
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                          itemCount: state.orders.length,
                          itemBuilder: (context, index) {
                            final order = state.orders[index];
                            final isCompleting =
                                state.completingOrderId == order.id;

                            return KitchenOrderCard(
                              order: order,
                              isCompleting: isCompleting,
                              onComplete: () => _confirmAndComplete(order),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
