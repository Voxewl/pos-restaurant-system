import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/order_item.dart';
import '../services/api_service.dart';

class CheckoutDialog extends StatefulWidget {
  final Map<String, dynamic> order;
  final VoidCallback onOrderClosed;

  const CheckoutDialog({
    super.key,
    required this.order,
    required this.onOrderClosed,
  });

  @override
  State<CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<CheckoutDialog> {
  // Brand Palette
  static const Color _slateDark = Color(0xFF0F172A);
  static const Color _slateMuted = Color(0xFF64748B);
  static const Color _slateBg = Color(0xFFF8FAFC);
  static const Color _borderColor = Color(0xFFE2E8F0);
  static const Color _emerald = Color(0xFF059669);
  static const Color _emeraldLight = Color(0xFFECFDF5);
  static const Color _accentBlue = Color(0xFF2563EB);

  String _paymentMethod = 'CASH';
  bool _isPercentageDiscount = true;
  bool _isSubmitting = false;
  bool _isLoadingItems = true;
  List<dynamic> _orderItems = [];

  final TextEditingController _discountCtrl = TextEditingController();
  final TextEditingController _cashCtrl = TextEditingController();

  String get _tableName => (widget.order['table_number'] ?? 'Table').toString();
  String get _waiterName => (widget.order['waiter_name'] ?? 'Staff').toString();
  int get _guestCount =>
      int.tryParse((widget.order['guest_count'] ?? 1).toString()) ?? 1;

  // Live subtotal computed from current order items (updates on add, delete, transfer, or price edit)
  double get _originalTotal {
    if (_isLoadingItems) {
      return double.tryParse(
        (widget.order['total_amount'] ?? widget.order['total'] ?? 0.0)
            .toString(),
      ) ??
          0.0;
    }
    final sum = _orderItems.fold<double>(0.0, (acc, item) {
      final qty = int.tryParse((item['quantity'] ?? 1).toString()) ?? 1;
      final price = double.tryParse((item['price'] ?? 0.0).toString()) ?? 0.0;
      return acc + (qty * price);
    });
    return double.parse(sum.toStringAsFixed(2));
  }

  double? get _parsedDiscount {
    final text = _discountCtrl.text.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  bool get _hasActiveDiscount {
    final val = _parsedDiscount;
    return val != null && val > 0;
  }

  double get _discountAmount {
    if (!_hasActiveDiscount) return 0.0;
    final val = _parsedDiscount!;
    if (_isPercentageDiscount) {
      final clampedPct = val.clamp(0.0, 100.0);
      return double.parse(
        (_originalTotal * (clampedPct / 100.0)).toStringAsFixed(2),
      );
    } else {
      return double.parse(val.clamp(0.0, _originalTotal).toStringAsFixed(2));
    }
  }

  double get _finalTotal {
    final discounted = (_originalTotal - _discountAmount).clamp(
      0.0,
      _originalTotal,
    );
    return double.parse(discounted.toStringAsFixed(2));
  }

  double get _changeDue {
    if (_paymentMethod != 'CASH') return 0.0;
    final cash = double.tryParse(_cashCtrl.text.trim()) ?? 0.0;
    if (cash <= _finalTotal) return 0.0;
    return double.parse((cash - _finalTotal).toStringAsFixed(2));
  }

  @override
  void initState() {
    super.initState();
    _loadOrderItems();
  }

  Future<void> _loadOrderItems({bool refreshParent = false}) async {
    try {
      final items = await ApiService.fetchTableItems(_tableName);
      if (!mounted) return;
      setState(() {
        _orderItems = items is List ? items : [];
        _isLoadingItems = false;
      });
      if (refreshParent) {
        widget.onOrderClosed();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingItems = false);
    }
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _cashCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : _emerald,
      ),
    );
  }

  // --- 1. ADD FORGOTTEN FOOD / DRINK ITEM DIALOG ---
  Future<void> _openAddItemDialog() async {
    List<dynamic> menuItems = [];
    bool loadingMenu = true;
    String searchQuery = '';
    String selectedCategory = 'All';
    Map<String, dynamic>? selectedMenuItem;
    int quantity = 1;
    bool isSaving = false;
    final notesCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            if (loadingMenu) {
              ApiService.fetchMenu().then((data) {
                if (!ctx.mounted) return;
                setDialogState(() {
                  menuItems = data is List ? data : [];
                  loadingMenu = false;
                });
              }).catchError((e) {
                if (!ctx.mounted) return;
                setDialogState(() => loadingMenu = false);
              });
            }

            final categories = <String>{'All'};
            for (final m in menuItems) {
              final cat = (m['category_name'] ?? '').toString().trim();
              if (cat.isNotEmpty) categories.add(cat);
            }

            final filteredItems = menuItems.where((m) {
              final name = (m['item_name'] ?? m['name'] ?? '')
                  .toString()
                  .toLowerCase();
              final cat = (m['category_name'] ?? '').toString();
              final matchesCat =
                  selectedCategory == 'All' || cat == selectedCategory;
              final matchesSearch =
                  searchQuery.isEmpty || name.contains(searchQuery.toLowerCase());
              return matchesCat && matchesSearch;
            }).toList();

            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _emeraldLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.add_shopping_cart_rounded,
                      color: _emerald,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Add Item to $_tableName',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _slateDark,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: loadingMenu
                    ? const SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator()),
                )
                    : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Search Bar
                    TextField(
                      onChanged: (val) =>
                          setDialogState(() => searchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Search menu items...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        filled: true,
                        fillColor: _slateBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                          const BorderSide(color: _borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                          const BorderSide(color: _borderColor),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Category Filter Chips
                    SizedBox(
                      height: 34,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: categories.map((cat) {
                          final active = selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: active,
                              onSelected: (_) => setDialogState(
                                    () => selectedCategory = cat,
                              ),
                              selectedColor: _slateDark,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color:
                                active ? Colors.white : _slateDark,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Menu Item List
                    Container(
                      height: 210,
                      decoration: BoxDecoration(
                        border: Border.all(color: _borderColor),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: filteredItems.isEmpty
                          ? const Center(
                        child: Text(
                          'No matching menu items.',
                          style: TextStyle(color: _slateMuted),
                        ),
                      )
                          : ListView.separated(
                        itemCount: filteredItems.length,
                        separatorBuilder: (_, __) =>
                        const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final item = filteredItems[idx];
                          final id = item['item_id'] ?? item['id'];
                          final isSelected = selectedMenuItem !=
                              null &&
                              (selectedMenuItem!['item_id'] ??
                                  selectedMenuItem!['id']) ==
                                  id;
                          final isAvailable =
                              item['is_available'] ?? true;
                          final price = double.tryParse(
                            (item['price'] ?? 0).toString(),
                          ) ??
                              0.0;

                          return ListTile(
                            dense: true,
                            selected: isSelected,
                            selectedTileColor: _emeraldLight,
                            enabled: isAvailable,
                            onTap: () => setDialogState(
                                  () => selectedMenuItem =
                              Map<String, dynamic>.from(item),
                            ),
                            title: Text(
                              (item['item_name'] ??
                                  item['name'] ??
                                  '')
                                  .toString(),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: isAvailable
                                    ? _slateDark
                                    : Colors.grey,
                              ),
                            ),
                            subtitle: Text(
                              isAvailable
                                  ? (item['category_name'] ?? '')
                                  .toString()
                                  : 'Out of stock',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isAvailable
                                    ? _slateMuted
                                    : Colors.red,
                              ),
                            ),
                            trailing: Text(
                              '\$${price.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? _emerald
                                    : _slateDark,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Quantity Stepper + Kitchen Note
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: _slateBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove, size: 18),
                                onPressed: quantity > 1
                                    ? () => setDialogState(
                                      () => quantity--,
                                )
                                    : null,
                              ),
                              Text(
                                '$quantity',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add, size: 18),
                                onPressed: () =>
                                    setDialogState(() => quantity++),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: notesCtrl,
                            decoration: InputDecoration(
                              hintText: 'Kitchen note (optional)',
                              filled: true,
                              fillColor: _slateBg,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: _borderColor,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: _borderColor,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                  isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _emerald,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: (selectedMenuItem == null || isSaving)
                      ? null
                      : () async {
                    setDialogState(() => isSaving = true);
                    try {
                      final itemId = selectedMenuItem!['item_id'] ??
                          selectedMenuItem!['id'];
                      final itemName = (selectedMenuItem!['item_name'] ??
                          selectedMenuItem!['name'])
                          .toString();
                      final itemPrice = double.tryParse(
                        (selectedMenuItem!['price'] ?? 0).toString(),
                      ) ??
                          0.0;

                      await ApiService.submitOrder(
                        tableNumber: _tableName,
                        guestCount: _guestCount,
                        waiterName: _waiterName,
                        items: [
                          OrderItem(
                            itemId: itemId,
                            itemName: itemName,
                            price: itemPrice,
                            quantity: quantity,
                            notes: notesCtrl.text.trim(),
                          ),
                        ],
                      );

                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      await _loadOrderItems(refreshParent: true);
                      _showSnack(
                        'Added ${quantity}x $itemName to $_tableName',
                      );
                    } catch (e) {
                      setDialogState(() => isSaving = false);
                      _showSnack('$e', isError: true);
                    }
                  },
                  icon: isSaving
                      ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add to Order'),
                ),
              ],
            );
          },
        );
      },
    );
    notesCtrl.dispose();
  }

  // --- 2. EDIT SINGLE ORDER ITEM PRICE (DOES NOT CHANGE SYSTEM MENU PRICE) ---
  Future<void> _openEditItemPriceDialog(Map<String, dynamic> item) async {
    final int orderItemId = item['id'];
    final String itemName = (item['item_name'] ?? 'Item').toString();
    final double currentPrice =
        double.tryParse((item['price'] ?? 0).toString()) ?? 0.0;
    final double menuPrice =
        double.tryParse((item['menu_price'] ?? currentPrice).toString()) ??
            currentPrice;
    final bool hasCustomPrice = item['custom_price'] != null;

    final priceCtrl = TextEditingController(
      text: currentPrice.toStringAsFixed(2),
    );
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.price_change_rounded,
                      color: _accentBlue,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Adjust Price: $itemName',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _slateDark,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _slateBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'System Menu Price:',
                            style: TextStyle(fontSize: 12.5, color: _slateMuted),
                          ),
                          Text(
                            '\$${menuPrice.toStringAsFixed(2)} (unchanged)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _slateDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: priceCtrl,
                      autofocus: true,
                      keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                      ],
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _slateDark,
                      ),
                      decoration: InputDecoration(
                        labelText: 'New Unit Price for This Order (\$)',
                        prefixIcon: const Icon(Icons.attach_money_rounded),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Only updates the price on this check without changing the menu catalog.',
                      style: TextStyle(fontSize: 11.5, color: _slateMuted),
                    ),
                  ],
                ),
              ),
              actions: [
                if (hasCustomPrice)
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        await ApiService.updateOrderItemPrice(
                          orderItemId,
                          null,
                        );
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        await _loadOrderItems(refreshParent: true);
                        _showSnack(
                          'Reset $itemName to \$${menuPrice.toStringAsFixed(2)}',
                        );
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        _showSnack('$e', isError: true);
                      }
                    },
                    child: const Text('Reset to Menu Price'),
                  ),
                TextButton(
                  onPressed:
                  isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accentBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                    final newPrice =
                    double.tryParse(priceCtrl.text.trim());
                    if (newPrice == null || newPrice < 0) {
                      _showSnack('Enter a valid price', isError: true);
                      return;
                    }
                    setDialogState(() => isSaving = true);
                    try {
                      await ApiService.updateOrderItemPrice(
                        orderItemId,
                        newPrice,
                      );
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      await _loadOrderItems(refreshParent: true);
                      _showSnack(
                        'Updated $itemName to \$${newPrice.toStringAsFixed(2)} for this check',
                      );
                    } catch (e) {
                      setDialogState(() => isSaving = false);
                      _showSnack('$e', isError: true);
                    }
                  },
                  child: const Text('Apply Price'),
                ),
              ],
            );
          },
        );
      },
    );
    priceCtrl.dispose();
  }

  // --- 3. TRANSFER ITEM TO ANOTHER ACTIVE TABLE DIALOG ---
  Future<void> _openTransferItemDialog(Map<String, dynamic> item) async {
    final int orderItemId = item['id'];
    final String itemName = (item['item_name'] ?? 'Item').toString();
    final int maxQty = int.tryParse((item['quantity'] ?? 1).toString()) ?? 1;

    List<dynamic> activeTables = [];
    bool loadingTables = true;
    String? selectedTargetTable;
    int transferQty = maxQty;
    bool isTransferring = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            if (loadingTables) {
              ApiService.fetchActiveTables().then((data) {
                if (!ctx.mounted) return;
                final list = data is List ? data : [];
                final seen = <String>{};
                final filtered = <dynamic>[];

                for (final t in list) {
                  final tNum = (t['table_number'] ?? '').toString().trim();
                  final key = tNum.toLowerCase();
                  if (tNum.isNotEmpty &&
                      key != _tableName.toLowerCase() &&
                      seen.add(key)) {
                    filtered.add(t);
                  }
                }

                setDialogState(() {
                  activeTables = filtered;
                  loadingTables = false;
                });
              }).catchError((_) {
                if (!ctx.mounted) return;
                setDialogState(() => loadingTables = false);
              });
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      color: Colors.amber.shade900,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Transfer $itemName',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _slateDark,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 380,
                child: loadingTables
                    ? const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                )
                    : activeTables.isEmpty
                    ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No other tables currently have an active check.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: _slateMuted,
                    ),
                  ),
                )
                    : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Move from $_tableName to another active check:',
                      style: const TextStyle(
                        fontSize: 13,
                        color: _slateMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedTargetTable,
                      decoration: InputDecoration(
                        labelText: 'Destination Active Table',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: activeTables
                          .map<DropdownMenuItem<String>>((t) {
                        final tNum =
                        (t['table_number'] ?? '').toString();
                        final waiter =
                        (t['waiter_name'] ?? 'Staff').toString();
                        return DropdownMenuItem<String>(
                          value: tNum,
                          child: Row(
                            mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '$tNum ($waiter)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade100,
                                  borderRadius:
                                  BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Active Check',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => setDialogState(
                            () => selectedTargetTable = val,
                      ),
                    ),
                    if (maxQty > 1) ...[
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Quantity to transfer:',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: _slateBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.remove,
                                    size: 18,
                                  ),
                                  onPressed: transferQty > 1
                                      ? () => setDialogState(
                                        () => transferQty--,
                                  )
                                      : null,
                                ),
                                Text(
                                  '$transferQty of $maxQty',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                IconButton(
                                  icon:
                                  const Icon(Icons.add, size: 18),
                                  onPressed: transferQty < maxQty
                                      ? () => setDialogState(
                                        () => transferQty++,
                                  )
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                  isTransferring ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                if (activeTables.isNotEmpty)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _slateDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: (selectedTargetTable == null || isTransferring)
                        ? null
                        : () async {
                      setDialogState(() => isTransferring = true);
                      try {
                        final res = await ApiService.transferOrderItem(
                          orderItemId,
                          selectedTargetTable!,
                          quantity: transferQty,
                        );
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);

                        final bool sourceClosed = res is Map &&
                            res['source_table_closed'] == true;
                        if (sourceClosed && mounted) {
                          Navigator.pop(context);
                          widget.onOrderClosed();
                          _showSnack(
                            'Transferred ${transferQty}x $itemName to $selectedTargetTable ($_tableName is now free)',
                          );
                        } else {
                          await _loadOrderItems(refreshParent: true);
                          _showSnack(
                            'Transferred ${transferQty}x $itemName to $selectedTargetTable',
                          );
                        }
                      } catch (e) {
                        setDialogState(() => isTransferring = false);
                        _showSnack('$e', isError: true);
                      }
                    },
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: const Text('Transfer Item'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  // --- 4. DELETE ORDER ITEM CONFIRMATION ---
  Future<void> _confirmDeleteOrderItem(Map<String, dynamic> item) async {
    final int orderItemId = item['id'];
    final String itemName = (item['item_name'] ?? 'Item').toString();
    final int qty = int.tryParse((item['quantity'] ?? 1).toString()) ?? 1;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Remove Item from Check?',
          style: TextStyle(fontWeight: FontWeight.w700, color: _slateDark),
        ),
        content: Text(
          'Remove ${qty}x $itemName from $_tableName? Any linked inventory ingredients will be restored to stock.',
          style: const TextStyle(color: _slateMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Item'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.deleteOrderItem(orderItemId);
      await _loadOrderItems(refreshParent: true);
      _showSnack('Removed ${qty}x $itemName');
    } catch (e) {
      _showSnack('$e', isError: true);
    }
  }

  Future<void> _finalizeCheckout() async {
    final int orderId = widget.order['order_id'] ?? widget.order['id'];
    final String cashText = _cashCtrl.text.trim();
    final double cashEntered = double.tryParse(cashText) ?? 0.0;

    if (_paymentMethod == 'CASH' &&
        cashText.isNotEmpty &&
        cashEntered < _finalTotal) {
      _showSnack(
        'Cash received is less than the final total.',
        isError: true,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final success = await ApiService.checkoutTable(
        orderId: orderId,
        paymentMethod: _paymentMethod,
        totalAmount: _finalTotal,
        cashReceived: _paymentMethod == 'CASH'
            ? (cashText.isEmpty ? _finalTotal : cashEntered)
            : _finalTotal,
      );

      if (!mounted) return;

      if (success) {
        Navigator.pop(context);
        widget.onOrderClosed();
        _showSnack(
          '$_tableName closed (\$${_finalTotal.toStringAsFixed(2)})!',
        );
      } else {
        setState(() => _isSubmitting = false);
        _showSnack('Failed to close table.', isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showSnack('Checkout error: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 20,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 830, maxHeight: 620),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeaderBar(),
              const Divider(height: 1, color: _borderColor),
              Flexible(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // LEFT PANE: ORDER RECEIPT + ADD ITEM BUTTON
                    Expanded(
                      flex: 5,
                      child: Container(
                        color: _slateBg,
                        padding: const EdgeInsets.all(20),
                        child: _buildReceiptPane(),
                      ),
                    ),
                    const VerticalDivider(width: 1, color: _borderColor),

                    // RIGHT PANE: DISCOUNT & PAYMENT CONTROLS
                    Expanded(
                      flex: 6,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: _buildPaymentPane(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      color: Colors.white,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _slateDark,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.point_of_sale_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Checkout — $_tableName',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: _slateDark,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Text(
                      '$_guestCount ${_guestCount == 1 ? 'Guest' : 'Guests'}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _slateMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Served by $_waiterName',
                style: const TextStyle(fontSize: 12.5, color: _slateMuted),
              ),
            ],
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Close',
            onPressed: _isSubmitting ? null : () => Navigator.pop(context),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF1F5F9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.close_rounded, size: 20, color: _slateDark),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptPane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.receipt_long_rounded,
              size: 16,
              color: _slateMuted,
            ),
            const SizedBox(width: 6),
            Text(
              'ORDER SUMMARY',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // SCROLLABLE ITEMIZED LIST + BOTTOM-RIGHT "+ Add Item" BUTTON
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Stack(
              children: [
                _isLoadingItems
                    ? const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : _orderItems.isEmpty
                    ? Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 36),
                    child: Text(
                      'No items on this check yet',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ),
                )
                    : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 10, 6, 54),
                  itemCount: _orderItems.length,
                  separatorBuilder: (_, __) => const Divider(
                    height: 14,
                    color: Color(0xFFF1F5F9),
                  ),
                  itemBuilder: (context, index) {
                    final item = Map<String, dynamic>.from(
                      _orderItems[index],
                    );
                    final int qty = int.tryParse(
                      (item['quantity'] ?? 1).toString(),
                    ) ??
                        1;
                    final double unitPrice = double.tryParse(
                      (item['price'] ?? 0).toString(),
                    ) ??
                        0.0;
                    final double menuPrice = double.tryParse(
                      (item['menu_price'] ?? unitPrice)
                          .toString(),
                    ) ??
                        unitPrice;
                    final bool isCustomPrice =
                        item['custom_price'] != null &&
                            (unitPrice - menuPrice).abs() > 0.001;
                    final double lineTotal = qty * unitPrice;
                    final String notes =
                    (item['notes'] ?? '').toString().trim();

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '${qty}x',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _slateDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                (item['item_name'] ?? 'Item')
                                    .toString(),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _slateDark,
                                ),
                              ),
                              if (notes.isNotEmpty)
                                Text(
                                  notes,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic,
                                    color: _slateMuted,
                                  ),
                                ),
                              if (isCustomPrice)
                                Text(
                                  'Adjusted from \$${(menuPrice * qty).toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: _accentBlue,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '\$${lineTotal.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isCustomPrice
                                ? _accentBlue
                                : _slateDark,
                          ),
                        ),

                        // THREE-DOT ACTION MENU (Edit Price, Transfer, Delete)
                        PopupMenuButton<String>(
                          tooltip: 'Item options',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            size: 18,
                            color: _slateMuted,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onSelected: (action) {
                            if (action == 'edit_price') {
                              _openEditItemPriceDialog(item);
                            } else if (action == 'transfer') {
                              _openTransferItemDialog(item);
                            } else if (action == 'delete') {
                              _confirmDeleteOrderItem(item);
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem<String>(
                              value: 'edit_price',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.price_change_rounded,
                                    size: 18,
                                    color: _accentBlue,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Edit Price',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'transfer',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.swap_horiz_rounded,
                                    size: 18,
                                    color: Colors.amber.shade900,
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'Transfer Table',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(height: 6),
                            const PopupMenuItem<String>(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: Colors.red,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Delete Item',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),

                // BOTTOM-RIGHT "+ Add Item" BUTTON
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Material(
                    color: _slateDark,
                    borderRadius: BorderRadius.circular(10),
                    elevation: 2,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _isSubmitting ? null : _openAddItemDialog,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Add Item',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // TOTALS BREAKDOWN CARD
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
              _hasActiveDiscount ? _emerald.withOpacity(0.4) : _borderColor,
              width: _hasActiveDiscount ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Subtotal',
                    style: TextStyle(fontSize: 13, color: _slateMuted),
                  ),
                  Text(
                    '\$${_originalTotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: _slateDark,
                    ),
                  ),
                ],
              ),
              if (_hasActiveDiscount) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isPercentageDiscount
                          ? 'Discount (${_parsedDiscount!.clamp(0.0, 100.0).toStringAsFixed(_parsedDiscount! % 1 == 0 ? 0 : 1)}%)'
                          : 'Discount',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber.shade900,
                      ),
                    ),
                    Text(
                      '-\$${_discountAmount.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ],
                ),
              ],
              const Divider(height: 18, color: _borderColor),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text(
                    'Total Due',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _slateDark,
                    ),
                  ),
                  if (!_hasActiveDiscount)
                    Text(
                      '\$${_originalTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _emerald,
                        letterSpacing: -0.5,
                      ),
                    )
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        CustomPaint(
                          foregroundPainter: _DiagonalStrikePainter(
                            color: Colors.grey.shade500,
                            strokeWidth: 2.0,
                          ),
                          child: Text(
                            '\$${_originalTotal.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '\$${_finalTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            color: _emerald,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentPane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. DISCOUNT SECTION
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'APPLY DISCOUNT',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: _slateMuted,
              ),
            ),
            Row(
              children: [5, 10, 15, 20].map((pct) {
                final isSelected = _isPercentageDiscount &&
                    _parsedDiscount != null &&
                    _parsedDiscount == pct.toDouble();
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _discountCtrl.clear();
                        } else {
                          _isPercentageDiscount = true;
                          _discountCtrl.text = pct.toString();
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? _slateDark
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isSelected ? _slateDark : _borderColor,
                        ),
                      ),
                      child: Text(
                        '$pct%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : _slateDark,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _discountCtrl,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _slateDark,
                ),
                decoration: InputDecoration(
                  hintText: _isPercentageDiscount
                      ? 'Enter % discount'
                      : 'Enter \$ amount off',
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.normal,
                    color: Colors.grey.shade400,
                  ),
                  filled: true,
                  fillColor: _slateBg,
                  prefixIcon: Icon(
                    _isPercentageDiscount
                        ? Icons.percent_rounded
                        : Icons.attach_money_rounded,
                    size: 19,
                    color: _slateMuted,
                  ),
                  suffixIcon: _discountCtrl.text.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _discountCtrl.clear();
                      setState(() {});
                    },
                  )
                      : null,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _slateDark, width: 1.5),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _buildUnitToggle(),
          ],
        ),

        const SizedBox(height: 22),

        // 2. PAYMENT METHOD CARDS
        const Text(
          'PAYMENT METHOD',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: _slateMuted,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildPaymentOptionCard(
                value: 'CASH',
                title: 'Cash',
                subtitle: 'Drawer & Change',
                icon: Icons.payments_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildPaymentOptionCard(
                value: 'CARD',
                title: 'Card Terminal',
                subtitle: 'Credit / Debit',
                icon: Icons.credit_card_rounded,
              ),
            ),
          ],
        ),

        // 3. CASH TENDERED & CHANGE DUE
        if (_paymentMethod == 'CASH') ...[
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'CASH RECEIVED',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: _slateMuted,
                ),
              ),
              Row(
                children: [
                  _quickCashChip('Exact', _finalTotal),
                  const SizedBox(width: 6),
                  _quickCashChip('\$20', 20),
                  const SizedBox(width: 6),
                  _quickCashChip('\$50', 50),
                  const SizedBox(width: 6),
                  _quickCashChip('\$100', 100),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cashCtrl,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: _slateDark,
            ),
            decoration: InputDecoration(
              hintText: _finalTotal.toStringAsFixed(2),
              hintStyle: TextStyle(
                fontWeight: FontWeight.normal,
                color: Colors.grey.shade400,
              ),
              filled: true,
              fillColor: _slateBg,
              prefixIcon: const Icon(
                Icons.attach_money_rounded,
                size: 20,
                color: _slateDark,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _accentBlue, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.currency_exchange_rounded,
                      size: 18,
                      color: _accentBlue,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Change Due',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _slateDark,
                      ),
                    ),
                  ],
                ),
                Text(
                  '\$${_changeDue.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: _accentBlue,
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),

        // 4. ACTION BUTTONS
        Row(
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: _slateMuted,
                side: const BorderSide(color: _borderColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isSubmitting ? null : () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _emerald,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isSubmitting ? null : _finalizeCheckout,
                icon: _isSubmitting
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.check_circle_rounded, size: 20),
                label: Text(
                  'Finalize & Charge \$${_finalTotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUnitToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleSegment(
            label: '%',
            selected: _isPercentageDiscount,
            onTap: () {
              setState(() => _isPercentageDiscount = true);
            },
          ),
          _toggleSegment(
            label: '\$',
            selected: !_isPercentageDiscount,
            onTap: () {
              setState(() => _isPercentageDiscount = false);
            },
          ),
        ],
      ),
    );
  }

  Widget _toggleSegment({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: selected
              ? [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: selected ? _slateDark : _slateMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentOptionCard({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool isSelected = _paymentMethod == value;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _paymentMethod = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? _emeraldLight : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? _emerald : _borderColor,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? _emerald : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 20,
                color: isSelected ? Colors.white : _slateMuted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? _emerald : _slateDark,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11, color: _slateMuted),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: _emerald, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _quickCashChip(String label, double amount) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        setState(() {
          _cashCtrl.text = amount.toStringAsFixed(2);
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _borderColor),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _slateDark,
          ),
        ),
      ),
    );
  }
}

class _DiagonalStrikePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _DiagonalStrikePainter({
    this.color = Colors.grey,
    this.strokeWidth = 2.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(-2, size.height - 2),
      Offset(size.width + 2, 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _DiagonalStrikePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}