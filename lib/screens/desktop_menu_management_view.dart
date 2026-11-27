import 'package:flutter/material.dart';
import '../services/api_service.dart';

class DesktopMenuManagementView extends StatefulWidget {
  const DesktopMenuManagementView({super.key});

  @override
  State<DesktopMenuManagementView> createState() => _DesktopMenuManagementViewState();
}

class _DesktopMenuManagementViewState extends State<DesktopMenuManagementView> {
  bool _isLoading = true;
  List<dynamic> _printers = [];
  List<dynamic> _categories = [];
  List<dynamic> _menuItems = [];

  // Category Controllers
  final TextEditingController _catNameCtrl = TextEditingController();
  int? _selectedPrinterForCat;

  // Menu Item Controllers
  final TextEditingController _itemNameCtrl = TextEditingController();
  final TextEditingController _itemPriceCtrl = TextEditingController();
  final TextEditingController _itemIngredientsCtrl = TextEditingController();
  int? _selectedCatForItem;

  @override
  void initState() {
    super.initState();
    _loadMenuData();
  }

  @override
  void dispose() {
    _catNameCtrl.dispose();
    _itemNameCtrl.dispose();
    _itemPriceCtrl.dispose();
    _itemIngredientsCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMenuData() async {
    setState(() => _isLoading = true);
    try {
      final categories = await ApiService.fetchCategories();
      final printers = await ApiService.fetchPrinters();
      final menu = await ApiService.fetchMenu();

      if (!mounted) return;
      setState(() {
        _categories = categories;
        _printers = printers;
        _menuItems = menu;

        // Reset dropdown selections if their referenced item was deleted
        if (_selectedPrinterForCat != null &&
            !_printers.any((p) => (p['id'] ?? p['printer_id']) == _selectedPrinterForCat)) {
          _selectedPrinterForCat = null;
        }
        if (_selectedCatForItem != null &&
            !_categories.any((c) => (c['id'] ?? c['category_id']) == _selectedCatForItem)) {
          _selectedCatForItem = null;
        }

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('Error loading menu data: $e', isError: true);
    }
  }

  Future<void> _addCategory() async {
    final String name = _catNameCtrl.text.trim();
    if (name.isEmpty) {
      _showSnackBar('Please enter a Category Name', isError: true);
      return;
    }

    try {
      final success = await ApiService.createCategory(name, _selectedPrinterForCat);
      if (success) {
        _catNameCtrl.clear();
        setState(() => _selectedPrinterForCat = null);
        _showSnackBar('Category "$name" added!');
        _loadMenuData();
      }
    } catch (e) {
      _showSnackBar('Failed to add category: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteCategory(int catId, String catName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
          'Deleting "$catName" will also remove all menu items assigned to this category. Continue?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final success = await ApiService.deleteCategory(catId);
      if (success) {
        _showSnackBar('Category deleted!');
        _loadMenuData();
      }
    } catch (e) {
      _showSnackBar('Failed to delete category: $e', isError: true);
    }
  }

  Future<void> _addMenuItem() async {
    final String name = _itemNameCtrl.text.trim();
    final double price = double.tryParse(_itemPriceCtrl.text.trim()) ?? 0.0;
    final String ingredients = _itemIngredientsCtrl.text.trim();

    if (name.isEmpty || price <= 0 || _selectedCatForItem == null) {
      _showSnackBar('Please fill in Item Name, valid Price, and select a Category', isError: true);
      return;
    }

    try {
      final success = await ApiService.createMenuItem(
        name,
        price,
        _selectedCatForItem!,
        description: ingredients,
      );
      if (success) {
        _itemNameCtrl.clear();
        _itemPriceCtrl.clear();
        _itemIngredientsCtrl.clear();
        setState(() => _selectedCatForItem = null);
        _showSnackBar('Menu Item "$name" added! Click "Edit / Recipe" to link inventory.');
        _loadMenuData();
      }
    } catch (e) {
      _showSnackBar('Failed to add item: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteMenuItem(int itemId, String itemName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Menu Item?'),
        content: Text('Are you sure you want to delete "$itemName"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final success = await ApiService.deleteMenuItem(itemId);
      if (success) {
        _showSnackBar('Menu item deleted!');
        _loadMenuData();
      }
    } catch (e) {
      _showSnackBar('Failed to delete menu item: $e', isError: true);
    }
  }

  void _showEditItemDialog(Map<String, dynamic> item) {
    bool dishSaved = false;
    showDialog(
      context: context,
      builder: (ctx) => _EditMenuItemDialog(
        item: item,
        categories: _categories,
        onSaved: () {
          dishSaved = true;
        },
      ),
    ).then((_) {
      // Always refresh menu margins in case recipe ingredients were added/removed
      _loadMenuData();
      if (dishSaved) {
        _showSnackBar('Dish and recipe updated!');
      }
    });
  }

  void _showSnackBar(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: isError ? Colors.red : Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. CREATE CATEGORY FORM
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Create Category & Assign Printer',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _catNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Category Name',
                            hintText: 'e.g. Appetizers',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _selectedPrinterForCat,
                          decoration: const InputDecoration(
                            labelText: 'Target Station Printer',
                            border: OutlineInputBorder(),
                          ),
                          items: _printers.map<DropdownMenuItem<int>>((printer) {
                            final int id = printer['id'] ?? printer['printer_id'];
                            final String name = printer['name'] ?? printer['printer_name'] ?? 'Printer $id';
                            return DropdownMenuItem<int>(value: id, child: Text(name));
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedPrinterForCat = val),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade800, foregroundColor: Colors.white),
                    onPressed: _addCategory,
                    child: const Text('Add Category'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 2. ADD MENU ITEM FORM
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Add Menu Item', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _itemNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Item Name',
                            hintText: 'e.g. Garlic Bread',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _itemPriceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Price (\$)',
                            hintText: '8.50',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<int>(
                          value: _selectedCatForItem,
                          decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                          items: _categories.map<DropdownMenuItem<int>>((cat) {
                            final int id = cat['id'] ?? cat['category_id'];
                            final String name = cat['name'] ?? cat['category_name'] ?? 'Category $id';
                            return DropdownMenuItem<int>(value: id, child: Text(name));
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedCatForItem = val),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _itemIngredientsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Kitchen Prep Note / Description (Optional)',
                      hintText: 'e.g. Bread, Garlic, Butter',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade800, foregroundColor: Colors.white),
                    onPressed: _addMenuItem,
                    child: const Text('Add Item to Menu'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // 3. ACTIVE CATEGORIES TABLE
          const Text('Active Categories', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Card(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Category ID', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Name', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Routed Printer', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: _categories.map((cat) {
                      final int catId = cat['id'] ?? cat['category_id'];
                      final String catName = cat['name'] ?? cat['category_name'] ?? '';
                      return DataRow(cells: [
                        DataCell(Text('$catId')),
                        DataCell(Text(catName, style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(Text(cat['printer_name'] ?? 'Kitchen Printer', style: const TextStyle(color: Colors.blue))),
                        DataCell(
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                            onPressed: () => _confirmDeleteCategory(catId, catName),
                            icon: const Icon(Icons.delete, size: 16),
                            label: const Text('Delete'),
                          ),
                        ),
                      ]);
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // 4. CURRENT MENU ITEMS & PROFITABILITY TABLE
          const Text(
            'Current Menu Items & Food-Cost Margins',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Name', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Sell Price', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Food Cost', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Net Profit', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Margin %', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Routed Printer', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: _menuItems.map((item) {
                      final int itemId = item['item_id'] ?? item['id'];
                      final String itemName = item['item_name'] ?? item['name'] ?? '';
                      final double price = double.tryParse((item['price'] ?? 0.0).toString()) ?? 0.0;
                      final double foodCost = double.tryParse((item['food_cost'] ?? 0.0).toString()) ?? 0.0;
                      final double profit = double.tryParse((item['profit'] ?? (price - foodCost)).toString()) ?? 0.0;
                      final double margin = double.tryParse((item['margin_percent'] ?? 0.0).toString()) ?? 0.0;
                      final bool hasRecipe = item['has_recipe'] ?? false;

                      Color marginBg = Colors.grey.shade200;
                      Color marginText = Colors.grey.shade700;
                      if (hasRecipe) {
                        if (margin >= 65) {
                          marginBg = Colors.green.shade100;
                          marginText = Colors.green.shade900;
                        } else if (margin >= 40) {
                          marginBg = Colors.orange.shade100;
                          marginText = Colors.orange.shade900;
                        } else {
                          marginBg = Colors.red.shade100;
                          marginText = Colors.red.shade900;
                        }
                      }

                      return DataRow(cells: [
                        DataCell(Text(itemName, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(item['category_name'] ?? '')),
                        DataCell(Text('\$${price.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(Text(hasRecipe ? '\$${foodCost.toStringAsFixed(2)}' : '—')),
                        DataCell(
                          Text(
                            hasRecipe ? '\$${profit.toStringAsFixed(2)}' : '—',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: !hasRecipe
                                  ? Colors.grey
                                  : (profit >= 0 ? Colors.green.shade700 : Colors.red.shade700),
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: marginBg, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              hasRecipe ? '${margin.toStringAsFixed(1)}%' : 'No recipe',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: marginText),
                            ),
                          ),
                        ),
                        DataCell(Text(item['printer_name'] ?? 'Kitchen Printer', style: const TextStyle(color: Colors.blue))),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton.icon(
                                onPressed: () => _showEditItemDialog(item),
                                icon: const Icon(Icons.edit, size: 18, color: Colors.blue),
                                label: const Text('Edit / Recipe', style: TextStyle(color: Colors.blue)),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                                onPressed: () => _confirmDeleteMenuItem(itemId, itemName),
                                icon: const Icon(Icons.delete, size: 16),
                                label: const Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      ]);
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditMenuItemDialog extends StatefulWidget {
  final Map<String, dynamic> item;
  final List<dynamic> categories;
  final VoidCallback onSaved;

  const _EditMenuItemDialog({
    required this.item,
    required this.categories,
    required this.onSaved,
  });

  @override
  State<_EditMenuItemDialog> createState() => _EditMenuItemDialogState();
}

class _EditMenuItemDialogState extends State<_EditMenuItemDialog> {
  late TextEditingController _nameCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _notesCtrl;
  int? _selectedCategoryId;

  bool _loadingRecipe = true;
  List<dynamic> _inventoryItems = [];
  List<dynamic> _recipeItems = [];

  int? _selectedInventoryId;
  final TextEditingController _qtyCtrl = TextEditingController();

  int get _menuItemId => widget.item['item_id'] ?? widget.item['id'];

  Map<String, dynamic>? get _selectedInventoryItem {
    if (_selectedInventoryId == null) return null;
    for (final inv in _inventoryItems) {
      if (inv['id'] == _selectedInventoryId) {
        return Map<String, dynamic>.from(inv);
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.item['item_name'] ?? widget.item['name']);
    _priceCtrl = TextEditingController(text: widget.item['price'].toString());
    _notesCtrl = TextEditingController(text: widget.item['ingredients'] ?? '');

    final initialCat = widget.item['category_id'];
    if (widget.categories.any((c) => (c['id'] ?? c['category_id']) == initialCat)) {
      _selectedCategoryId = initialCat;
    }

    _loadRecipeData();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _notesCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRecipeData() async {
    setState(() => _loadingRecipe = true);
    try {
      final inv = await ApiService.fetchInventory();
      final rec = await ApiService.fetchRecipe(_menuItemId);
      if (!mounted) return;
      setState(() {
        _inventoryItems = inv;
        _recipeItems = rec;
        if (_selectedInventoryId != null && !_inventoryItems.any((i) => i['id'] == _selectedInventoryId)) {
          _selectedInventoryId = null;
        }
        _loadingRecipe = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingRecipe = false);
    }
  }

  Future<void> _addIngredientToRecipe() async {
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
    if (_selectedInventoryId == null || qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select an ingredient or prep batch and enter a quantity greater than 0.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final ok = await ApiService.addRecipeIngredient(_menuItemId, _selectedInventoryId!, qty);
      if (ok) {
        _qtyCtrl.clear();
        setState(() => _selectedInventoryId = null);
        await _loadRecipeData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding ingredient: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _removeIngredient(int recipeId) async {
    try {
      final ok = await ApiService.removeRecipeIngredient(recipeId);
      if (ok) {
        await _loadRecipeData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error removing ingredient: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _saveDishDetails() async {
    final name = _nameCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim());

    if (name.isEmpty || price == null || price <= 0 || _selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid Dish Name, Sell Price, and Category.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      await ApiService.updateMenuItem(
        _menuItemId,
        name,
        price,
        _selectedCategoryId!,
        ingredients: _notesCtrl.text.trim(),
      );
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving dish: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Live Food-Cost & Margin Calculation
    final double sellPrice = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final double totalFoodCost = _recipeItems.fold(0.0, (sum, r) {
      final qty = double.tryParse(r['quantity_required'].toString()) ?? 0.0;
      final unitCost = double.tryParse((r['unit_cost'] ?? 0.0).toString()) ?? 0.0;
      return sum + (qty * unitCost);
    });
    final double netProfit = sellPrice - totalFoodCost;
    final double marginPercent = sellPrice > 0 ? (netProfit / sellPrice) * 100 : 0.0;
    final double foodCostPercent = sellPrice > 0 ? (totalFoodCost / sellPrice) * 100 : 0.0;

    final selectedUnitAbbr = _selectedInventoryItem?['abbreviation']?.toString() ?? '';

    return AlertDialog(
      title: Text('Edit Dish & Recipe: ${widget.item['item_name'] ?? widget.item['name']}'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // DISH DETAILS
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Item Name', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      onChanged: (_) => setState(() {}), // Live-update profit margin on price change
                      decoration: const InputDecoration(labelText: 'Sell Price (\$)', border: OutlineInputBorder()),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _selectedCategoryId,
                      decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                      items: widget.categories.map<DropdownMenuItem<int>>((c) {
                        return DropdownMenuItem<int>(
                          value: c['id'] ?? c['category_id'],
                          child: Text(c['name'] ?? c['category_name']),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedCategoryId = val),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Kitchen Prep Note (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),

              const Divider(height: 28),

              // LIVE FOOD-COST & PROFIT MARGIN SUMMARY CARD
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: marginPercent >= 65
                      ? Colors.green.shade50
                      : (marginPercent >= 40 ? Colors.orange.shade50 : Colors.red.shade50),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: marginPercent >= 65
                        ? Colors.green.shade300
                        : (marginPercent >= 40 ? Colors.orange.shade300 : Colors.red.shade300),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _metricColumn('Sell Price', '\$${sellPrice.toStringAsFixed(2)}', Colors.black87),
                    _metricColumn(
                      'Food Cost',
                      '\$${totalFoodCost.toStringAsFixed(2)} (${foodCostPercent.toStringAsFixed(1)}%)',
                      Colors.blue.shade900,
                    ),
                    _metricColumn(
                      'Net Profit',
                      '\$${netProfit.toStringAsFixed(2)}',
                      netProfit >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                    ),
                    _metricColumn(
                      'Profit Margin',
                      '${marginPercent.toStringAsFixed(1)}%',
                      marginPercent >= 65
                          ? Colors.green.shade800
                          : (marginPercent >= 40 ? Colors.orange.shade900 : Colors.red.shade800),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // RECIPE BUILDER SECTION
              const Text(
                'Inventory Recipe — Raw Ingredients & Prep Batches (Auto-Deducted on Order)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int>(
                      value: _selectedInventoryId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Ingredient or Prep Batch',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: _inventoryItems.map<DropdownMenuItem<int>>((inv) {
                        final cost = double.tryParse((inv['unit_cost'] ?? 0.0).toString()) ?? 0.0;
                        final bool isSubRecipe = inv['is_sub_recipe'] == true;
                        final String prefix = isSubRecipe ? '[PREP] ' : '';
                        return DropdownMenuItem<int>(
                          value: inv['id'],
                          child: Text(
                            '$prefix${inv['name']} (\$${cost.toStringAsFixed(4)}/${inv['abbreviation']})',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: isSubRecipe ? FontWeight.w600 : FontWeight.normal,
                              color: isSubRecipe ? Colors.deepPurple.shade700 : null,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedInventoryId = val),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Qty Used',
                        hintText: 'e.g. 200',
                        suffixText: selectedUnitAbbr.isNotEmpty ? selectedUnitAbbr : null,
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                    onPressed: _addIngredientToRecipe,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // LINKED INGREDIENTS LIST WITH LINE COSTS
              Container(
                height: 175,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _loadingRecipe
                    ? const Center(child: CircularProgressIndicator())
                    : _recipeItems.isEmpty
                    ? Center(
                  child: Text(
                    'No inventory ingredients or prep batches linked yet.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
                    : ListView.separated(
                  itemCount: _recipeItems.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, i) {
                    final r = _recipeItems[i];
                    final qty = double.tryParse(r['quantity_required'].toString()) ?? 0.0;
                    final unitCost = double.tryParse((r['unit_cost'] ?? 0.0).toString()) ?? 0.0;
                    final lineCost = qty * unitCost;

                    return ListTile(
                      dense: true,
                      title: Text(r['ingredient_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '$qty ${r['abbreviation']} × \$${unitCost.toStringAsFixed(4)}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '\$${lineCost.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            onPressed: () => _removeIngredient(r['id']),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade800, foregroundColor: Colors.white),
          onPressed: _saveDishDetails,
          child: const Text('Save Dish Info'),
        ),
      ],
    );
  }

  Widget _metricColumn(String label, String value, Color valueColor) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: valueColor)),
      ],
    );
  }
}