import 'package:flutter/material.dart';
import '../services/api_service.dart';

class DesktopMenuManagementView extends StatefulWidget {
  const DesktopMenuManagementView({super.key});

  @override
  State<DesktopMenuManagementView> createState() =>
      _DesktopMenuManagementViewState();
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
            !_printers.any(
                  (p) => (p['id'] ?? p['printer_id']) == _selectedPrinterForCat,
            )) {
          _selectedPrinterForCat = null;
        }
        if (_selectedCatForItem != null &&
            !_categories.any(
                  (c) => (c['id'] ?? c['category_id']) == _selectedCatForItem,
            )) {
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
      final success =
      await ApiService.createCategory(name, _selectedPrinterForCat);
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 10),
            Text('Delete Category?'),
          ],
        ),
        content: Text(
          'Deleting "$catName" will also remove all menu items assigned to this category. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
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
      _showSnackBar(
        'Please fill in Item Name, valid Price, and select a Category',
        isError: true,
      );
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
        _showSnackBar(
          'Menu Item "$name" added! Click "Edit / Recipe" to link inventory.',
        );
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
            SizedBox(width: 10),
            Text('Delete Menu Item?'),
          ],
        ),
        content: Text('Are you sure you want to delete "$itemName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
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
      SnackBar(
        content: Text(text),
        backgroundColor:
        isError ? const Color(0xFFDC2626) : const Color(0xFF15803D),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final int itemsWithRecipes =
        _menuItems.where((item) => item['has_recipe'] == true).length;

    return Container(
      color: const Color(0xFFF4F6F9),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER & OVERVIEW METRICS
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Menu & Recipe Management',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Configure categories, station printer routing, menu pricing, and ingredient food-cost margins.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: _loadMenuData,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Refresh'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1E293B),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    label: 'Categories',
                    value: '${_categories.length}',
                    icon: Icons.category_outlined,
                    accentColor: const Color(0xFF1D4ED8),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildStatCard(
                    label: 'Menu Items',
                    value: '${_menuItems.length}',
                    icon: Icons.restaurant_menu,
                    accentColor: const Color(0xFF0F766E),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildStatCard(
                    label: 'Recipe Costed Items',
                    value: '$itemsWithRecipes / ${_menuItems.length}',
                    icon: Icons.analytics_outlined,
                    accentColor: const Color(0xFF15803D),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildStatCard(
                    label: 'Station Printers',
                    value: '${_printers.length}',
                    icon: Icons.print_outlined,
                    accentColor: const Color(0xFF4338CA),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 1. CREATE CATEGORY FORM
            _buildSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader(
                    icon: Icons.create_new_folder_outlined,
                    title: 'Create Category & Assign Printer',
                    subtitle:
                    'Group items and route tickets automatically to a station printer.',
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _catNameCtrl,
                          decoration: _inputDecoration(
                            labelText: 'Category Name',
                            hintText: 'e.g. Appetizers',
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _selectedPrinterForCat,
                          decoration: _inputDecoration(
                            labelText: 'Target Station Printer',
                          ),
                          items: _printers.map<DropdownMenuItem<int>>((printer) {
                            final int id = printer['id'] ?? printer['printer_id'];
                            final String name = printer['name'] ??
                                printer['printer_name'] ??
                                'Printer $id';
                            return DropdownMenuItem<int>(
                              value: id,
                              child: Text(name),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => _selectedPrinterForCat = val),
                        ),
                      ),
                      const SizedBox(width: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1E40AF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: _addCategory,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'Add Category',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. ADD MENU ITEM FORM
            _buildSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader(
                    icon: Icons.add_circle_outline,
                    title: 'Add Menu Item',
                    subtitle:
                    'Create a new dish with its selling price, category, and optional kitchen notes.',
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _itemNameCtrl,
                          decoration: _inputDecoration(
                            labelText: 'Item Name',
                            hintText: 'e.g. Garlic Bread',
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: TextField(
                          controller: _itemPriceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: _inputDecoration(
                            labelText: 'Price (\$)',
                            hintText: '8.50',
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<int>(
                          value: _selectedCatForItem,
                          decoration: _inputDecoration(labelText: 'Category'),
                          items: _categories.map<DropdownMenuItem<int>>((cat) {
                            final int id = cat['id'] ?? cat['category_id'];
                            final String name = cat['name'] ??
                                cat['category_name'] ??
                                'Category $id';
                            return DropdownMenuItem<int>(
                              value: id,
                              child: Text(name),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => _selectedCatForItem = val),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _itemIngredientsCtrl,
                          decoration: _inputDecoration(
                            labelText: 'Kitchen Prep Note / Description (Optional)',
                            hintText: 'e.g. Bread, Garlic, Butter',
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1E40AF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: _addMenuItem,
                        icon: const Icon(Icons.restaurant, size: 18),
                        label: const Text(
                          'Add Item to Menu',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. ACTIVE CATEGORIES TABLE
            _buildSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                    child: _buildSectionHeader(
                      icon: Icons.folder_open_outlined,
                      title: 'Active Categories',
                      subtitle:
                      'Manage existing categories and verify station printer assignments.',
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  _categories.isEmpty
                      ? _buildEmptyTableState('No categories created yet.')
                      : LayoutBuilder(
                    builder: (context, constraints) =>
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: constraints.maxWidth,
                            ),
                            child: DataTable(
                              headingRowColor: WidgetStateProperty.all(
                                const Color(0xFFF8FAFC),
                              ),
                              dataRowMinHeight: 54,
                              dataRowMaxHeight: 62,
                              columns: const [
                                DataColumn(
                                  label: Text(
                                    'Category ID',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Name',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Routed Printer',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Actions',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                              ],
                              rows: _categories.map((cat) {
                                final int catId =
                                    cat['id'] ?? cat['category_id'];
                                final String catName =
                                    cat['name'] ?? cat['category_name'] ?? '';
                                final String printerName =
                                    cat['printer_name'] ?? 'Kitchen Printer';
                                return DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        '#$catId',
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        catName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEFF6FF),
                                          borderRadius:
                                          BorderRadius.circular(6),
                                          border: Border.all(
                                            color: const Color(0xFFBFDBFE),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.print,
                                              size: 14,
                                              color: Color(0xFF1D4ED8),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              printerName,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF1D4ED8),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                          const Color(0xFFDC2626),
                                        ),
                                        onPressed: () =>
                                            _confirmDeleteCategory(
                                              catId,
                                              catName,
                                            ),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                        ),
                                        label: const Text('Delete'),
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 4. CURRENT MENU ITEMS & PROFITABILITY TABLE
            _buildSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                    child: _buildSectionHeader(
                      icon: Icons.receipt_long_outlined,
                      title: 'Current Menu Items & Food-Cost Margins',
                      subtitle:
                      'Review menu pricing, linked recipe costs, net profit, and margin performance.',
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  _menuItems.isEmpty
                      ? _buildEmptyTableState(
                    'No menu items added yet. Use the form above to add your first dish.',
                  )
                      : LayoutBuilder(
                    builder: (context, constraints) =>
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: constraints.maxWidth,
                            ),
                            child: DataTable(
                              headingRowColor: WidgetStateProperty.all(
                                const Color(0xFFF8FAFC),
                              ),
                              dataRowMinHeight: 58,
                              dataRowMaxHeight: 66,
                              columns: const [
                                DataColumn(
                                  label: Text(
                                    'Name',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Category',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Sell Price',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Food Cost',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Net Profit',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Margin %',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Routed Printer',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Actions',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                              ],
                              rows: _menuItems.map((item) {
                                final int itemId =
                                    item['item_id'] ?? item['id'];
                                final String itemName =
                                    item['item_name'] ?? item['name'] ?? '';
                                final double price = double.tryParse(
                                  (item['price'] ?? 0.0).toString(),
                                ) ??
                                    0.0;
                                final double foodCost = double.tryParse(
                                  (item['food_cost'] ?? 0.0).toString(),
                                ) ??
                                    0.0;
                                final double profit = double.tryParse(
                                  (item['profit'] ?? (price - foodCost))
                                      .toString(),
                                ) ??
                                    0.0;
                                final double margin = double.tryParse(
                                  (item['margin_percent'] ?? 0.0)
                                      .toString(),
                                ) ??
                                    0.0;
                                final bool hasRecipe =
                                    item['has_recipe'] ?? false;

                                Color marginBg = const Color(0xFFF1F5F9);
                                Color marginText = const Color(0xFF475569);
                                Color marginBorder = const Color(0xFFCBD5E1);
                                if (hasRecipe) {
                                  if (margin >= 65) {
                                    marginBg = const Color(0xFFDCFCE7);
                                    marginText = const Color(0xFF15803D);
                                    marginBorder = const Color(0xFF86EFAC);
                                  } else if (margin >= 40) {
                                    marginBg = const Color(0xFFFEF3C7);
                                    marginText = const Color(0xFFB45309);
                                    marginBorder = const Color(0xFFFCD34D);
                                  } else {
                                    marginBg = const Color(0xFFFEE2E2);
                                    marginText = const Color(0xFFB91C1C);
                                    marginBorder = const Color(0xFFFCA5A5);
                                  }
                                }

                                return DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        itemName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        item['category_name'] ?? '',
                                        style: const TextStyle(
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        '\$${price.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        hasRecipe
                                            ? '\$${foodCost.toStringAsFixed(2)}'
                                            : '—',
                                        style: TextStyle(
                                          color: hasRecipe
                                              ? const Color(0xFF334155)
                                              : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        hasRecipe
                                            ? '\$${profit.toStringAsFixed(2)}'
                                            : '—',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: !hasRecipe
                                              ? const Color(0xFF94A3B8)
                                              : (profit >= 0
                                              ? const Color(0xFF15803D)
                                              : const Color(0xFFDC2626)),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: marginBg,
                                          borderRadius:
                                          BorderRadius.circular(999),
                                          border:
                                          Border.all(color: marginBorder),
                                        ),
                                        child: Text(
                                          hasRecipe
                                              ? '${margin.toStringAsFixed(1)}%'
                                              : 'No recipe',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: marginText,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        item['printer_name'] ??
                                            'Kitchen Printer',
                                        style: const TextStyle(
                                          color: Color(0xFF1D4ED8),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _showEditItemDialog(item),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 16,
                                            ),
                                            label: const Text('Edit / Recipe'),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                              const Color(0xFF1E40AF),
                                              side: const BorderSide(
                                                color: Color(0xFFBFDBFE),
                                              ),
                                              padding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 8,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                BorderRadius.circular(7),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          IconButton(
                                            tooltip: 'Delete item',
                                            style: IconButton.styleFrom(
                                              foregroundColor:
                                              const Color(0xFFDC2626),
                                            ),
                                            onPressed: () =>
                                                _confirmDeleteMenuItem(
                                                  itemId,
                                                  itemName,
                                                ),
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 20,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String labelText,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF1E40AF), width: 1.6),
      ),
    );
  }

  Widget _buildSurfaceCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF1E40AF)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTableState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Center(
        child: Text(
          message,
          style: const TextStyle(color: Color(0xFF64748B), fontSize: 13.5),
        ),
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
  static const Color _bgSurface = Color(0xFFFFFFFF);
  static const Color _bgSubtle = Color(0xFFF8FAFC);
  static const Color _pillBg = Color(0xFFF1F5F9);
  static const Color _borderColor = Color(0xFFE2E8F0);
  static const Color _textPrimary = Color(0xFF0F172A);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _accentDark = Color(0xFF111827);
  static const Color _accentBlue = Color(0xFF1E40AF);
  static const Color _accentGreen = Color(0xFF15803D);
  static const Color _accentRed = Color(0xFFDC2626);
  static const Color _accentAmber = Color(0xFFB45309);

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
    _nameCtrl = TextEditingController(
      text: (widget.item['item_name'] ?? widget.item['name'] ?? '').toString(),
    );
    _priceCtrl = TextEditingController(
      text: (widget.item['price'] ?? '0.00').toString(),
    );
    _notesCtrl = TextEditingController(
      text: (widget.item['ingredients'] ?? '').toString(),
    );

    final initialCat = widget.item['category_id'];
    if (widget.categories
        .any((c) => (c['id'] ?? c['category_id']) == initialCat)) {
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
        if (_selectedInventoryId != null &&
            !_inventoryItems.any((i) => i['id'] == _selectedInventoryId)) {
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
          content: Text(
            'Select an ingredient or prep batch and enter a quantity greater than 0.',
          ),
          backgroundColor: _accentAmber,
        ),
      );
      return;
    }

    try {
      final ok = await ApiService.addRecipeIngredient(
        _menuItemId,
        _selectedInventoryId!,
        qty,
      );
      if (ok) {
        _qtyCtrl.clear();
        setState(() => _selectedInventoryId = null);
        await _loadRecipeData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding ingredient: $e'),
            backgroundColor: _accentRed,
          ),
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
          SnackBar(
            content: Text('Error removing ingredient: $e'),
            backgroundColor: _accentRed,
          ),
        );
      }
    }
  }

  Future<void> _saveDishDetails() async {
    final name = _nameCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim());

    if (name.isEmpty ||
        price == null ||
        price <= 0 ||
        _selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter a valid Dish Name, Sell Price, and Category.',
          ),
          backgroundColor: _accentRed,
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
          SnackBar(
            content: Text('Error saving dish: $e'),
            backgroundColor: _accentRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String displayName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (widget.item['item_name'] ?? widget.item['name'] ?? 'Dish')
        .toString();
    final double sellPrice = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final double totalFoodCost = _recipeItems.fold(0.0, (sum, r) {
      final qty = double.tryParse(r['quantity_required'].toString()) ?? 0.0;
      final unitCost =
          double.tryParse((r['unit_cost'] ?? 0.0).toString()) ?? 0.0;
      return sum + (qty * unitCost);
    });
    final double netProfit = sellPrice - totalFoodCost;
    final double marginPercent =
    sellPrice > 0 ? (netProfit / sellPrice) * 100 : 0.0;
    final double foodCostPercent =
    sellPrice > 0 ? (totalFoodCost / sellPrice) * 100 : 0.0;

    final selectedUnitAbbr =
        _selectedInventoryItem?['abbreviation']?.toString() ?? '';

    final Color marginAccent = marginPercent >= 65
        ? _accentGreen
        : (marginPercent >= 40 ? _accentAmber : _accentRed);

    return Dialog(
      backgroundColor: _bgSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _borderColor),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // TOP HEADER BAR
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _pillBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: const Icon(
                      Icons.restaurant_menu,
                      size: 20,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Edit Dish & Recipe • $displayName',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: _textPrimary,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0xFFA7F3D0),
                                ),
                              ),
                              child: Text(
                                '\$${sellPrice.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _accentGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.edit_note,
                              size: 15,
                              color: _accentBlue,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                _notesCtrl.text.trim().isNotEmpty
                                    ? 'Prep note: ${_notesCtrl.text.trim()}'
                                    : 'Configure pricing, kitchen prep notes, and ingredient recipes',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: _textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: _textSecondary),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: _borderColor),

            // SCROLLABLE BODY
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. DISH DETAILS SECTION
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _nameCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: _fieldDecoration(
                              label: 'Item Name',
                              hint: 'e.g. Craft Beer',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _priceCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: _fieldDecoration(
                              label: 'Sell Price (\$)',
                              hint: '7.00',
                            ),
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
                            decoration: _fieldDecoration(label: 'Category'),
                            items: widget.categories
                                .map<DropdownMenuItem<int>>((c) {
                              return DropdownMenuItem<int>(
                                value: c['id'] ?? c['category_id'],
                                child: Text(
                                  (c['name'] ?? c['category_name'] ?? '')
                                      .toString(),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) =>
                                setState(() => _selectedCategoryId = val),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _notesCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: _fieldDecoration(
                              label: 'Kitchen Prep Note (Optional)',
                              hint: 'e.g. Extra lime, no ice',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // 2. KPI SUMMARY STRIP
                    Row(
                      children: [
                        Expanded(
                          child: _buildKpiTile(
                            label: 'Sell Price',
                            value: '\$${sellPrice.toStringAsFixed(2)}',
                            valueColor: _textPrimary,
                            icon: Icons.attach_money,
                            iconBg: const Color(0xFFECFDF5),
                            iconColor: _accentGreen,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildKpiTile(
                            label: 'Food Cost',
                            value: '\$${totalFoodCost.toStringAsFixed(2)}',
                            subLabel: '${foodCostPercent.toStringAsFixed(1)}%',
                            valueColor: _textPrimary,
                            icon: Icons.inventory_2_outlined,
                            iconBg: const Color(0xFFEFF6FF),
                            iconColor: _accentBlue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildKpiTile(
                            label: 'Net Profit',
                            value: '\$${netProfit.toStringAsFixed(2)}',
                            valueColor:
                            netProfit >= 0 ? _accentGreen : _accentRed,
                            icon: Icons.trending_up,
                            iconBg: const Color(0xFFF0FDF4),
                            iconColor:
                            netProfit >= 0 ? _accentGreen : _accentRed,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildKpiTile(
                            label: 'Profit Margin',
                            value: '${marginPercent.toStringAsFixed(1)}%',
                            valueColor: marginAccent,
                            icon: Icons.pie_chart_outline,
                            iconBg: const Color(0xFFFFFBEB),
                            iconColor: marginAccent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // 3. RECIPE BUILDER SECTION
                    const Text(
                      'Inventory Recipe — Raw Ingredients & Prep Batches',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Linked ingredients and prep batches are auto-deducted on order and update food cost live.',
                      style: TextStyle(
                        fontSize: 12,
                        color: _textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<int>(
                            value: _selectedInventoryId,
                            isExpanded: true,
                            decoration: _fieldDecoration(
                              label: 'Select Ingredient or Prep Batch',
                              compact: true,
                            ),
                            items: _inventoryItems
                                .map<DropdownMenuItem<int>>((inv) {
                              final cost = double.tryParse(
                                (inv['unit_cost'] ?? 0.0).toString(),
                              ) ??
                                  0.0;
                              final bool isSubRecipe =
                                  inv['is_sub_recipe'] == true;
                              final String prefix = isSubRecipe ? '[PREP] ' : '';
                              return DropdownMenuItem<int>(
                                value: inv['id'],
                                child: Text(
                                  '$prefix${inv['name']} (\$${cost.toStringAsFixed(4)}/${inv['abbreviation']})',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: isSubRecipe
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: isSubRecipe
                                        ? const Color(0xFF6D28D9)
                                        : _textPrimary,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) =>
                                setState(() => _selectedInventoryId = val),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _qtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: _fieldDecoration(
                              label: 'Qty Used',
                              hint: 'e.g. 200',
                              suffixText: selectedUnitAbbr.isNotEmpty
                                  ? selectedUnitAbbr
                                  : null,
                              compact: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _accentDark,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 15,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _addIngredientToRecipe,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            'Add',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // LINKED INGREDIENTS LIST
                    Container(
                      height: 185,
                      decoration: BoxDecoration(
                        color: _bgSubtle,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _borderColor),
                      ),
                      child: _loadingRecipe
                          ? const Center(child: CircularProgressIndicator())
                          : _recipeItems.isEmpty
                          ? const Center(
                        child: Text(
                          'No inventory ingredients or prep batches linked yet.',
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      )
                          : ListView.separated(
                        itemCount: _recipeItems.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          color: _borderColor,
                        ),
                        itemBuilder: (ctx, i) {
                          final r = _recipeItems[i];
                          final qty = double.tryParse(
                            r['quantity_required'].toString(),
                          ) ??
                              0.0;
                          final unitCost = double.tryParse(
                            (r['unit_cost'] ?? 0.0).toString(),
                          ) ??
                              0.0;
                          final lineCost = qty * unitCost;
                          final String ingName =
                          (r['ingredient_name'] ?? '')
                              .toString();

                          return ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 15,
                              backgroundColor: const Color(0xFFE0E7FF),
                              child: Text(
                                ingName.isNotEmpty
                                    ? ingName[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _accentBlue,
                                ),
                              ),
                            ),
                            title: Text(
                              ingName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              '$qty ${r['abbreviation']} × \$${unitCost.toStringAsFixed(4)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: _textSecondary,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _pillBg,
                                    borderRadius:
                                    BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '\$${lineCost.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _textPrimary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  tooltip: 'Remove ingredient',
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: _accentRed,
                                    size: 20,
                                  ),
                                  onPressed: () =>
                                      _removeIngredient(r['id']),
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

            const Divider(height: 1, color: _borderColor),

            // FOOTER ACTIONS
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _textPrimary,
                      side: const BorderSide(color: _borderColor),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accentDark,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _saveDishDetails,
                    child: const Text(
                      'Save Dish Info',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? suffixText,
    bool compact = false,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffixText,
      filled: true,
      fillColor: _bgSubtle,
      contentPadding: compact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 11)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _accentBlue, width: 1.5),
      ),
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    String? subLabel,
    required Color valueColor,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 15, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: valueColor,
                  ),
                ),
              ),
              if (subLabel != null) ...[
                const SizedBox(width: 5),
                Text(
                  subLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}