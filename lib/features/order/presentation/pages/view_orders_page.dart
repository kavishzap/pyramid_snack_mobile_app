import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app.dart';
import '../../../../core/printing/print_helper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../menu/presentation/widgets/menu_empty_state.dart';
import '../../../menu/presentation/widgets/order_confirmed_dialog.dart';
import '../../../menu/presentation/widgets/menu_shimmer.dart';
import '../../data/models/order_model.dart';
import '../bloc/orders_cubit.dart';
import '../bloc/orders_state.dart';
import '../widgets/order_card.dart';
import 'modify_order_page.dart';

class ViewOrdersPage extends StatefulWidget {
  const ViewOrdersPage({super.key});

  @override
  State<ViewOrdersPage> createState() => _ViewOrdersPageState();
}

class _ViewOrdersPageState extends State<ViewOrdersPage> {
  @override
  void initState() {
    super.initState();
    context.read<OrdersCubit>().loadOrders();
  }

  Future<void> _refreshOrders() async {
    await context.read<OrdersCubit>().loadOrders();
  }

  Future<void> _openModify(OrderModel order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ModifyOrderPage(orderId: order.id),
      ),
    );
    if (!mounted) return;
    await _refreshOrders();
  }

  void _printOrder(OrderModel order) {
    printOrderReceipt(context, order);
  }

  void _sendToKitchen(OrderModel order) {
    printKitchenTicket(context, order);
  }

  void _splitBill() {
    context.goToSplitBill();
  }

  Future<void> _confirmAndComplete(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Complete bill?'),
          content: Text(
            'Complete ${order.orderNumber}? The order will be marked completed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Complete Bill'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final completed = await context.read<OrdersCubit>().completeOrder(order.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          completed
              ? '${order.orderNumber} completed'
              : 'Could not complete ${order.orderNumber}. Please try again.',
        ),
      ),
    );
  }

  Future<void> _confirmAndCancel(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Cancel order?'),
          content: Text(
            order.isOpen
                ? 'Cancel unserved items on ${order.orderNumber}? Items already served stay on the bill.'
                : 'Cancel ${order.orderNumber}? It will stay in the list as cancelled and will not be included in compiled bills.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
              child: const Text('Cancel order'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final kitchenItems = order.items.where((item) => item.isSent).toList();
    final cancelled = order.isOpen
        ? await context.read<OrdersCubit>().cancelOpenOrder(order.id)
        : await context.read<OrdersCubit>().cancelOrder(order.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cancelled
              ? '${order.orderNumber} cancelled'
              : 'Could not cancel ${order.orderNumber}. Please try again.',
        ),
      ),
    );

    if (cancelled && order.isOpen && kitchenItems.isNotEmpty) {
      final sendToKitchen = await showOrderConfirmedDialog(
        context: context,
        orderNumber: order.orderNumber,
        title: 'Items Removed',
        message: 'Send a cancel ticket to the kitchen?',
      );
      if (!sendToKitchen || !mounted) return;
      await printKitchenCancelTicket(
        context,
        order: order,
        items: kitchenItems,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final useSplit = isLandscape && size.width >= 700;
    final padding = useSplit ? 24.0 : 20.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('View Orders'),
        actions: [
          IconButton(
            onPressed: () => showPrinterSetup(context),
            icon: const Icon(Icons.print_outlined),
            tooltip: 'Printer setup',
          ),
          IconButton(
            onPressed: _refreshOrders,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: BlocBuilder<OrdersCubit, OrdersState>(
        builder: (context, state) {
          if (state.status == OrdersStatus.loading) {
            return const MenuShimmer();
          }

          if (state.status == OrdersStatus.error) {
            return MenuEmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load orders',
              message: state.errorMessage ?? 'Please try again.',
              actionLabel: 'Retry',
              onAction: _refreshOrders,
            );
          }

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refreshOrders,
                  child: state.orders.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 120),
                            MenuEmptyState(
                              icon: Icons.receipt_long_outlined,
                              title: 'No recent orders',
                              message:
                                  'Orders from the last 36 hours show up here.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            padding,
                            8,
                            padding,
                            20,
                          ),
                          itemCount: state.orders.length + 1,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Text(
                                'Last 36 hours · ${state.orders.length} orders',
                                style: Theme.of(context).textTheme.bodyMedium,
                              );
                            }
                            final order = state.orders[index - 1];
                            return OrderCard(
                              order: order,
                              compact: isLandscape,
                              onPrint: () => _printOrder(order),
                              onSendToKitchen: order.isCancelled
                                  ? null
                                  : () => _sendToKitchen(order),
                              onModify: order.canModify
                                  ? () => _openModify(order)
                                  : null,
                              onComplete: order.isOpen
                                  ? () => _confirmAndComplete(order)
                                  : null,
                              onCancel: order.canCancel
                                  ? () => _confirmAndCancel(order)
                                  : null,
                            );
                          },
                        ),
                ),
              ),
              _ActionBar(
                canCompile: state.billableOrders.isNotEmpty,
                onCompile: () => context.goToCompileBill(),
                onSplit: _splitBill,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.canCompile,
    required this.onCompile,
    required this.onSplit,
  });

  final bool canCompile;
  final VoidCallback onCompile;
  final VoidCallback onSplit;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Compile Bill',
                  icon: Icons.receipt_long_outlined,
                  variant: AppButtonVariant.outline,
                  height: 48,
                  isEnabled: canCompile,
                  onPressed: onCompile,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Split Bill',
                  icon: Icons.call_split_rounded,
                  height: 48,
                  isEnabled: canCompile,
                  onPressed: onSplit,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
