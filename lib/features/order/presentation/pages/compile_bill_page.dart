import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/printing/print_helper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../menu/presentation/widgets/menu_empty_state.dart';
import '../../data/models/dining_table_model.dart';
import '../../data/models/order_model.dart';
import '../../data/repositories/dining_table_repository.dart';
import '../bloc/orders_cubit.dart';
import '../bloc/orders_state.dart';
import '../widgets/item_price_breakdown.dart';
import '../widgets/order_filter_widgets.dart';

class CompileBillPage extends StatefulWidget {
  const CompileBillPage({super.key});

  @override
  State<CompileBillPage> createState() => _CompileBillPageState();
}

class _CompileBillPageState extends State<CompileBillPage> {
  final _nameController = TextEditingController();
  final _tableRepository = DiningTableRepository();

  List<DiningTableModel> _tables = const [];
  String? _selectedTableId;
  bool _tablesLoading = true;
  String? _tablesError;

  List<OrderModel> _filtered = const [];
  bool _hasCompiled = false;
  String? _selectedCustomerKey;

  @override
  void initState() {
    super.initState();
    _loadTables();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadTables() async {
    setState(() {
      _tablesLoading = true;
      _tablesError = null;
    });
    try {
      final tables = await _tableRepository.getActiveTables();
      if (!mounted) return;
      setState(() {
        _tables = tables;
        _tablesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _tables = const [];
        _tablesLoading = false;
        _tablesError = 'Could not load tables.';
      });
    }
  }

  String? _tableIdForNumber(String tableNumber) {
    final number = int.tryParse(tableNumber.trim());
    if (number == null) return null;
    for (final table in _tables) {
      if (table.tableNumber == number) return table.id;
    }
    return null;
  }

  String get _selectedTableNumber {
    for (final table in _tables) {
      if (table.id == _selectedTableId) return '${table.tableNumber}';
    }
    return '';
  }

  void _compile(List<OrderModel> orders) {
    final table = _selectedTableNumber.toLowerCase();
    final name = _nameController.text.trim().toLowerCase();

    if (table.isEmpty && name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose a customer, or pick a table or name.'),
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _hasCompiled = true;
      _filtered = orders.where((order) {
        if (!order.isBillable) return false;
        final tableMatch =
            table.isEmpty || order.table.trim().toLowerCase() == table;
        final nameMatch =
            name.isEmpty || order.reference.trim().toLowerCase() == name;
        return tableMatch && nameMatch;
      }).toList();
    });
  }

  void _selectCustomer(CustomerOption customer, List<OrderModel> orders) {
    _nameController.text = customer.name;
    setState(() {
      _selectedTableId = _tableIdForNumber(customer.table);
      _selectedCustomerKey = '${customer.name.toLowerCase()}|${customer.table}';
    });
    _compile(orders);
  }

  void _printBill() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A customer name is required to print.')),
      );
      return;
    }
    if (_filtered.isEmpty) return;

    printCompiledBillReceipt(
      context,
      orders: _filtered,
      table: _selectedTableNumber,
      customerName: name,
      total: _compiledTotal,
    );
  }

  double get _compiledTotal =>
      _filtered.fold(0.0, (sum, order) => sum + order.orderTotal);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final useSplit = isLandscape && size.width >= 700;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final padding = useSplit ? 24.0 : 20.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Compile Bill'),
      ),
      body: BlocBuilder<OrdersCubit, OrdersState>(
        builder: (context, state) {
          final billable = state.billableOrders;
          final tableNumber = _selectedTableNumber.trim().toLowerCase();
          final customers = CustomerOption.fromOrders(
            tableNumber.isEmpty
                ? billable
                : billable
                    .where(
                      (order) =>
                          order.table.trim().toLowerCase() == tableNumber,
                    )
                    .toList(),
          );

          if (billable.isEmpty) {
            return const MenuEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Nothing to compile',
              message: 'Open bills from the last 36 hours will appear here.',
            );
          }

                          final picker = _PickerPane(
                            scrollable: useSplit,
            tables: _tables,
            selectedTableId: _selectedTableId,
            tablesLoading: _tablesLoading,
            tablesError: _tablesError,
            nameController: _nameController,
            customers: customers,
            selectedCustomerKey: _selectedCustomerKey,
            onRetryTables: _loadTables,
            onTableChanged: (table) {
              setState(() {
                _selectedTableId = table?.id;
                _selectedCustomerKey = null;
              });
            },
            onNameChanged: (_) {
              setState(() => _selectedCustomerKey = null);
            },
            onSelectCustomer: (customer) =>
                _selectCustomer(customer, billable),
            onCompile: () => _compile(billable),
          );

          if (useSplit) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(padding, 8, padding, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 360,
                      child: picker,
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: _ResultsPane(
                        hasCompiled: _hasCompiled,
                        orders: _filtered,
                        total: _compiledTotal,
                        canPrint: _filtered.isNotEmpty &&
                            _nameController.text.trim().isNotEmpty,
                        keyboardOpen: keyboardOpen,
                        onPrint: _printBill,
                        onChangeCustomer: () => setState(() {
                          _hasCompiled = false;
                          _filtered = const [];
                          _selectedCustomerKey = null;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(padding, 8, padding, 20),
                  children: [
                    picker,
                    if (_hasCompiled) ...[
                      const SizedBox(height: 16),
                      _ResultsPane(
                        hasCompiled: true,
                        orders: _filtered,
                        total: _compiledTotal,
                        canPrint: false,
                        keyboardOpen: keyboardOpen,
                        shrinkWrap: true,
                        onPrint: _printBill,
                        onChangeCustomer: () => setState(() {
                          _hasCompiled = false;
                          _filtered = const [];
                          _selectedCustomerKey = null;
                        }),
                      ),
                    ],
                  ],
                ),
              ),
              if (!keyboardOpen && _hasCompiled && _filtered.isNotEmpty)
                _PrintBar(
                  total: _compiledTotal,
                  isEnabled: _nameController.text.trim().isNotEmpty,
                  onPrint: _printBill,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PickerPane extends StatelessWidget {
  const _PickerPane({
    required this.tables,
    required this.selectedTableId,
    required this.tablesLoading,
    required this.nameController,
    required this.customers,
    required this.onRetryTables,
    required this.onTableChanged,
    required this.onNameChanged,
    required this.onSelectCustomer,
    required this.onCompile,
    this.scrollable = true,
    this.tablesError,
    this.selectedCustomerKey,
  });

  final List<DiningTableModel> tables;
  final String? selectedTableId;
  final bool tablesLoading;
  final String? tablesError;
  final TextEditingController nameController;
  final List<CustomerOption> customers;
  final String? selectedCustomerKey;
  final VoidCallback onRetryTables;
  final ValueChanged<DiningTableModel?> onTableChanged;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<CustomerOption> onSelectCustomer;
  final VoidCallback onCompile;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final children = <Widget>[
        DecoratedBox(
          decoration: AppDecorations.card(radius: 22),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: AppDecorations.iconTile(
                        AppColors.accentSoft,
                        radius: 14,
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Table & guest',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            'Or tap a customer card',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                DiningTableDropdown(
                  tables: tables,
                  selectedTableId: selectedTableId,
                  isLoading: tablesLoading,
                  error: tablesError,
                  onRetry: onRetryTables,
                  emptyLabel: 'Any table',
                  onChanged: onTableChanged,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  onChanged: onNameChanged,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  scrollPadding: const EdgeInsets.only(bottom: 140),
                  onSubmitted: (_) {
                    FocusScope.of(context).unfocus();
                    onCompile();
                  },
                  decoration: const InputDecoration(
                    labelText: 'Guest name',
                    hintText: 'Required to print',
                    filled: true,
                    fillColor: AppColors.surfaceMuted,
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                AppButton(
                  label: 'Compile',
                  height: 48,
                  onPressed: onCompile,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Customers', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        if (customers.isEmpty)
          Text(
            selectedTableId == null
                ? 'No named guests in the last 36 hours.'
                : 'No named guests at this table.',
            style: theme.textTheme.bodyMedium,
          )
        else
          for (var i = 0; i < customers.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            CustomerSelectTile(
              customer: customers[i],
              selected: selectedCustomerKey ==
                  '${customers[i].name.toLowerCase()}|${customers[i].table}',
              onTap: () => onSelectCustomer(customers[i]),
            ),
            ],
    ];

    if (scrollable) {
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: children,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _ResultsPane extends StatelessWidget {
  const _ResultsPane({
    required this.hasCompiled,
    required this.orders,
    required this.total,
    required this.canPrint,
    required this.keyboardOpen,
    required this.onPrint,
    this.onChangeCustomer,
    this.shrinkWrap = false,
  });

  final bool hasCompiled;
  final List<OrderModel> orders;
  final double total;
  final bool canPrint;
  final bool keyboardOpen;
  final VoidCallback onPrint;
  final VoidCallback? onChangeCustomer;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (!hasCompiled) {
      return DecoratedBox(
        decoration: AppDecorations.card(radius: 22),
        child: const MenuEmptyState(
          icon: Icons.touch_app_outlined,
          title: 'Pick a customer',
          message: 'Tap a customer card or compile by table and name.',
        ),
      );
    }

    if (orders.isEmpty) {
      final empty = DecoratedBox(
        decoration: AppDecorations.card(radius: 22),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.search_off_rounded,
                color: AppColors.textTertiary,
                size: 36,
              ),
              const SizedBox(height: 12),
              Text(
                'No matching orders',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Try another table or customer card.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onChangeCustomer != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onChangeCustomer,
                child: const Text('Change customer'),
              ),
            ),
          if (shrinkWrap) empty else Expanded(child: empty),
        ],
      );
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onChangeCustomer != null && shrinkWrap)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onChangeCustomer,
              child: const Text('Change customer'),
            ),
          ),
        DecoratedBox(
          decoration: AppDecorations.card(radius: 20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${orders.length} orders',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text('Ready to print', style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                Text(
                  CurrencyFormatter.format(total),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (shrinkWrap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 12),
          for (var i = 0; i < orders.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _CompiledOrderCard(order: orders[i]),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 12),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                _CompiledOrderCard(order: orders[index]),
          ),
        ),
        if (!keyboardOpen)
          AppButton(
            label: 'Print bill',
            icon: Icons.print_outlined,
            isEnabled: canPrint,
            onPressed: onPrint,
          ),
      ],
    );
  }
}

class _CompiledOrderCard extends StatelessWidget {
  const _CompiledOrderCard({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: AppDecorations.card(radius: 18),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(order.orderNumber, style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  CurrencyFormatter.format(order.orderTotal),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ItemPriceBreakdown(
              items: order.billableItems,
              dense: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _PrintBar extends StatelessWidget {
  const _PrintBar({
    required this.total,
    required this.isEnabled,
    required this.onPrint,
  });

  final double total;
  final bool isEnabled;
  final VoidCallback onPrint;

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text('Total', style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  Text(
                    CurrencyFormatter.format(total),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppButton(
                label: 'Print bill',
                icon: Icons.print_outlined,
                isEnabled: isEnabled,
                onPressed: onPrint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
