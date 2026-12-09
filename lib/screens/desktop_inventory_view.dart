import 'dart:core';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';

class DesktopInventoryView extends StatefulWidget {
  const DesktopInventoryView({super.key});

  @override
  State<DesktopInventoryView> createState() => _DesktopInventoryViewState();
}

class _DesktopInventoryViewState extends State<DesktopInventoryView> {
  // Waiter-aligned POS color tokens
  static final Color _primaryBlue = Colors.blue.shade800;
  static const Color _accentBlue = Colors.blueAccent;
  static final Color _softBlueBg = Colors.blue.shade50;
  static final Color _softBlueBorder = Colors.blue.shade200;
  static final Color _slateBorder = Colors.blueGrey.shade100;
  static final Color _surfaceTint = const Color(0xFFF8FAFC);

  bool _isLoading = true;
  List<dynamic> _inventory = [];
  List<dynamic> _units = [];
  List<dynamic> _logs = [];
  List<dynamic> _workers = [];

  // Tableware & Breakage State (stored locally + synced with inventory/workers)
  final List<Map<String, dynamic>> _tablewareItems = [
  {
  'id': 'tw_plates',
  'name': 'Dinner Plates',
  'category': 'Plates',
  'stock': 60.0,
  'minAlert': 20.0,
  'unitCost': 4.50,
  },
  {
  'id': 'tw_glasses',
  'name': 'Water / Drink Glasses',
  'category': 'Glassware',
  'stock': 50.0,
  'minAlert': 15.0,
  'unitCost': 2.25,
  },
  {
  'id': 'tw_forks',
  'name': 'Forks',
  'category': 'Cutlery',
  'stock': 80.0,
  'minAlert': 25.0,
  'unitCost': 1.20,
  },
  {
  'id': 'tw_spoons',
  'name': 'Spoons',
  'category': 'Cutlery',
  'stock': 80.0,
  'minAlert': 25.0,
  'unitCost': 1.20,
  },
  ];

  final List<Map<String, dynamic>> _breakageReports = [];

  // Sub-navigation: 'stock' | 'tableware' | 'breakage'
  String _activeSubTab = 'stock';

  // Search & Filter State (Ingredients & Prep)
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _stockFilter = 'ALL'; // 'ALL', 'LOW', 'PREP'

  // Search & Filter State (Tableware)
  final TextEditingController _tablewareSearchCtrl = TextEditingController();
  String _tablewareSearchQuery = '';
  String _tablewareCategoryFilter = 'ALL';

  // Filter State (Breakage)
  String _breakageDecisionFilter = 'ALL'; // 'ALL', 'PAY', 'FORGIVEN'
  String _breakageWorkerFilter = 'ALL';

  // Register Mode (Ingredients & Prep): 'single', 'bulk', 'prep'
  String _registerMode = 'single';

  // Common Register Controllers (Ingredients & Prep)
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _alertCtrl = TextEditingController();
  int? _selectedUnitId;

  // Single Entry Controllers
  final TextEditingController _stockCtrl = TextEditingController();
  final TextEditingController _costCtrl = TextEditingController();

  // Bulk / Box Registration Controllers
  final TextEditingController _boxCountCtrl = TextEditingController(text: '1');
  final TextEditingController _boxCostCtrl = TextEditingController();
  final TextEditingController _containersPerBoxCtrl = TextEditingController();
  final TextEditingController _amountPerContainerCtrl = TextEditingController();
  String? _bulkContainerUnit;

  // Prep / Sub-Recipe Registration Controllers
  final TextEditingController _yieldQtyCtrl = TextEditingController();

  // Tableware Registration Controllers
  final TextEditingController _twNameCtrl = TextEditingController();
  final TextEditingController _twStockCtrl = TextEditingController();
  final TextEditingController _twAlertCtrl = TextEditingController(text: '10');
  final TextEditingController _twCostCtrl = TextEditingController();
  String _twCategory = 'Plates';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _alertCtrl.dispose();
    _stockCtrl.dispose();
    _costCtrl.dispose();
    _boxCountCtrl.dispose();
    _boxCostCtrl.dispose();
    _containersPerBoxCtrl.dispose();
    _amountPerContainerCtrl.dispose();
    _yieldQtyCtrl.dispose();
    _tablewareSearchCtrl.dispose();
    _twNameCtrl.dispose();
    _twStockCtrl.dispose();
    _twAlertCtrl.dispose();
    _twCostCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    IconData? icon,
    String? suffixText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffixText,
      prefixIcon: icon != null ? Icon(icon, size: 19, color: _primaryBlue) : null,
      filled: true,
      fillColor: _surfaceTint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: _slateBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: _slateBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: _primaryBlue, width: 1.8),
      ),
    );
  }

  BoxDecoration _cardDecoration({Color? borderColor, Color? color}) {
    return BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: borderColor ?? _slateBorder),
      boxShadow: [
        BoxShadow(
          color: _primaryBlue.withValues(alpha: 0.04),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  ButtonStyle _primaryButtonStyle({Color? backgroundColor}) {
    return ElevatedButton.styleFrom(
      backgroundColor: backgroundColor ?? _primaryBlue,
      foregroundColor: Colors.white,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  // --- UNIT CONVERSION HELPERS ---
  List<String> _compatibleUnitsFor(String baseAbbr) {
    const volumeUnits = ['ml', 'L', 'gal', 'oz'];
    const weightUnits = ['g', 'kg', 'lb', 'oz'];

    if (['ml', 'L', 'gal'].contains(baseAbbr)) return volumeUnits;
    if (['g', 'kg', 'lb'].contains(baseAbbr)) return weightUnits;
    if (baseAbbr == 'oz') return ['oz', 'g', 'kg', 'lb', 'ml', 'L', 'gal'];
    return [baseAbbr];
  }

  double _convertToBaseUnit(double value, String fromAbbr, String baseAbbr) {
    if (fromAbbr == baseAbbr) return value;

    const weightFactorsToG = {'g': 1.0, 'kg': 1000.0, 'lb': 453.592, 'oz': 28.3495};
    const volumeFactorsToMl = {'ml': 1.0, 'L': 1000.0, 'gal': 3785.41, 'oz': 29.5735};

    if (['g', 'kg', 'lb'].contains(baseAbbr) && weightFactorsToG.containsKey(fromAbbr)) {
      final inGrams = value * weightFactorsToG[fromAbbr]!;
      return inGrams / weightFactorsToG[baseAbbr]!;
    }

    if (['ml', 'L', 'gal'].contains(baseAbbr) && volumeFactorsToMl.containsKey(fromAbbr)) {
      final inMl = value * volumeFactorsToMl[fromAbbr]!;
      return inMl / volumeFactorsToMl[baseAbbr]!;
    }

    if (baseAbbr == 'oz') {
      if (volumeFactorsToMl.containsKey(fromAbbr)) {
        return (value * volumeFactorsToMl[fromAbbr]!) / 29.5735;
      }
      if (weightFactorsToG.containsKey(fromAbbr)) {
        return (value * weightFactorsToG[fromAbbr]!) / 28.3495;
      }
    }

    return value;
  }

  String _getSelectedBaseAbbr() {
    if (_selectedUnitId == null) return '';
    final unit = _units.firstWhere(
          (u) => u['id'] == _selectedUnitId,
      orElse: () => null,
    );
    return unit != null ? (unit['abbreviation'] ?? '') : '';
  }

  Map<String, double> _calculateBulkValues({
    required double boxes,
    required double costPerBox,
    required double containersPerBox,
    required double amountPerContainer,
    required String containerUnit,
    required String baseUnit,
  }) {
    final totalContainers = boxes * containersPerBox;
    final convertedPerContainer = _convertToBaseUnit(amountPerContainer, containerUnit, baseUnit);
    final totalBaseStock = totalContainers * convertedPerContainer;
    final totalCost = boxes * costPerBox;
    final unitCost = totalBaseStock > 0 ? (totalCost / totalBaseStock) : 0.0;
    final costPerContainer = totalContainers > 0 ? (totalCost / totalContainers) : 0.0;

    return {
      'totalContainers': totalContainers,
      'convertedPerContainer': convertedPerContainer,
      'totalBaseStock': totalBaseStock,
      'totalCost': totalCost,
      'unitCost': unitCost,
      'costPerContainer': costPerContainer,
    };
  }

  List<String> _getWorkerNames() {
    final names = <String>[];
    for (final w in _workers) {
      if (w is Map) {
        final name = (w['full_name'] ?? w['display_name'] ?? w['name'] ?? w['waiter_name'] ?? '')
            .toString()
            .trim();
        if (name.isNotEmpty && !names.contains(name)) {
          names.add(name);
        }
      } else if (w != null && w.toString().trim().isNotEmpty) {
        final name = w.toString().trim();
        if (!names.contains(name)) names.add(name);
      }
    }
    return names;
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final units = await ApiService.fetchUnits();
      final inventory = await ApiService.fetchInventory();
      final logs = await ApiService.fetchInventoryLogs();

      List<dynamic> workers = [];
      try {
        workers = await ApiService.fetchWaiterReports(period: 'month');
      } catch (_) {
        try {
          workers = await ApiService.fetchWaiterPerformance();
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _units = units;
        _inventory = inventory;
        _logs = logs;
        _workers = workers;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('Error loading inventory: $e', isError: true);
    }
  }

  Future<void> _addInventoryItem() async {
    final name = _nameCtrl.text.trim();
    final alert = double.tryParse(_alertCtrl.text.trim()) ?? 0.0;

    if (name.isEmpty || _selectedUnitId == null) {
      _showSnackBar('Please enter a name and select a tracking unit.', isError: true);
      return;
    }

    final baseAbbr = _getSelectedBaseAbbr();
    double stock = 0.0;
    double cost = 0.0;
    double yieldQty = 1.0;
    final bool isSubRecipe = _registerMode == 'prep';

    if (_registerMode == 'prep') {
      yieldQty = double.tryParse(_yieldQtyCtrl.text.trim()) ?? 0.0;
      if (yieldQty <= 0) {
        _showSnackBar('Please enter how much 1 batch produces (Batch Yield).', isError: true);
        return;
      }
    } else if (_registerMode == 'bulk') {
      final boxes = double.tryParse(_boxCountCtrl.text.trim()) ?? 0.0;
      final costPerBox = double.tryParse(_boxCostCtrl.text.trim()) ?? 0.0;
      final containers = double.tryParse(_containersPerBoxCtrl.text.trim()) ?? 0.0;
      final amountEach = double.tryParse(_amountPerContainerCtrl.text.trim()) ?? 0.0;

      if (boxes <= 0 || containers <= 0 || amountEach <= 0) {
        _showSnackBar('Please fill in Boxes, Containers/Box, and Amount/Container.', isError: true);
        return;
      }

      final calc = _calculateBulkValues(
        boxes: boxes,
        costPerBox: costPerBox,
        containersPerBox: containers,
        amountPerContainer: amountEach,
        containerUnit: _bulkContainerUnit ?? baseAbbr,
        baseUnit: baseAbbr,
      );

      stock = calc['totalBaseStock']!;
      cost = calc['unitCost']!;
    } else {
      stock = double.tryParse(_stockCtrl.text.trim()) ?? 0.0;
      cost = double.tryParse(_costCtrl.text.trim()) ?? 0.0;
    }

    try {
      final created = await ApiService.createInventoryItem(
        name,
        _selectedUnitId!,
        double.parse(stock.toStringAsFixed(2)),
        alert,
        unitCost: double.parse(cost.toStringAsFixed(4)),
        isSubRecipe: isSubRecipe,
        yieldQuantity: yieldQty,
      );

      _nameCtrl.clear();
      _stockCtrl.clear();
      _alertCtrl.clear();
      _costCtrl.clear();
      _yieldQtyCtrl.clear();
      _boxCountCtrl.text = '1';
      _boxCostCtrl.clear();
      _containersPerBoxCtrl.clear();
      _amountPerContainerCtrl.clear();
      setState(() {
        _selectedUnitId = null;
        _bulkContainerUnit = null;
      });

      await _loadData();

      if (isSubRecipe && mounted) {
        _showSnackBar('Sub-recipe "$name" created! Now add its raw ingredients.');
        final fullCreated = _inventory.firstWhere(
              (i) => i['id'] == created['id'],
          orElse: () => {
            ...created,
            'abbreviation': baseAbbr,
          },
        );
        _showSubRecipeFormulaDialog(fullCreated);
      } else {
        _showSnackBar('Ingredient "$name" added to inventory!');
      }
    } catch (e) {
      _showSnackBar('Failed to add item: $e', isError: true);
    }
  }

  void _addTablewareItem({String? presetName, String? presetCategory, double? presetCost}) {
    final name = (presetName ?? _twNameCtrl.text).trim();
    final category = presetCategory ?? _twCategory;
    final stock = double.tryParse(_twStockCtrl.text.trim()) ?? (presetName != null ? 24.0 : 0.0);
    final alert = double.tryParse(_twAlertCtrl.text.trim()) ?? 10.0;
    final cost = presetCost ?? (double.tryParse(_twCostCtrl.text.trim()) ?? 0.0);

    if (name.isEmpty) {
      _showSnackBar('Please enter a tableware name (e.g. Plates, Forks, Spoons, Glasses).', isError: true);
      return;
    }

    setState(() {
      final existingIndex = _tablewareItems.indexWhere(
            (t) => t['name'].toString().toLowerCase() == name.toLowerCase(),
      );
      if (existingIndex >= 0) {
        final current = (double.tryParse(_tablewareItems[existingIndex]['stock'].toString()) ?? 0.0);
        _tablewareItems[existingIndex]['stock'] = current + (stock > 0 ? stock : 1.0);
        if (cost > 0) _tablewareItems[existingIndex]['unitCost'] = cost;
      } else {
        _tablewareItems.add({
          'id': 'tw_${DateTime.now().millisecondsSinceEpoch}',
          'name': name,
          'category': category,
          'stock': stock,
          'minAlert': alert,
          'unitCost': cost,
        });
      }
      if (presetName == null) {
        _twNameCtrl.clear();
        _twStockCtrl.clear();
        _twCostCtrl.clear();
      }
    });

    _showSnackBar('"$name" added/updated in Tableware & Utensils!');
  }

  void _showRestockTablewareDialog(Map<String, dynamic> item) {
    final addCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: (item['unitCost'] ?? 0.0).toString());
    final alertCtrl = TextEditingController(text: (item['minAlert'] ?? 10.0).toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Restock Tableware: ${item['name']}'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: addCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(
                  label: 'Quantity to Add (pcs)',
                  hint: 'e.g. 12',
                  icon: Icons.add_circle_outline,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: costCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(
                  label: 'Unit Replacement Cost (\$)',
                  icon: Icons.attach_money,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: alertCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: _fieldDecoration(
                  label: 'Low-Stock Alert (pcs)',
                  icon: Icons.notifications_none_rounded,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: _primaryButtonStyle(backgroundColor: Colors.green.shade700),
            onPressed: () {
              final added = double.tryParse(addCtrl.text.trim()) ?? 0.0;
              final newCost = double.tryParse(costCtrl.text.trim());
              final newAlert = double.tryParse(alertCtrl.text.trim());
              if (added <= 0) {
                _showSnackBar('Enter a quantity greater than 0.', isError: true);
                return;
              }
              setState(() {
                final current = double.tryParse(item['stock'].toString()) ?? 0.0;
                item['stock'] = current + added;
                if (newCost != null) item['unitCost'] = newCost;
                if (newAlert != null) item['minAlert'] = newAlert;
              });
              Navigator.pop(ctx);
              _showSnackBar('Added $added ${item['name']} to stock!');
            },
            child: const Text('Save Restock'),
          ),
        ],
      ),
    );
  }

  void _showReportBrokenDialog({Map<String, dynamic>? preselectedTableware}) {
    final workerNames = _getWorkerNames();
    String? selectedWorker = workerNames.isNotEmpty ? workerNames.first : null;
    final customWorkerCtrl = TextEditingController();

    final String selectedObject = preselectedTableware != null ? preselectedTableware['name'].toString() : '';
    final objectCtrl = TextEditingController(text: selectedObject);
    final qtyCtrl = TextEditingController(text: '1');
    final unitValueCtrl = TextEditingController(
      text: preselectedTableware != null ? (preselectedTableware['unitCost'] ?? '0').toString() : '0',
    );
    final notesCtrl = TextEditingController();

    String responsibilityDecision = 'PAY';
    bool deductFromTableware = preselectedTableware != null;
    String? linkedTablewareId = preselectedTableware?['id']?.toString();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
          final unitCost = double.tryParse(unitValueCtrl.text.trim()) ?? 0.0;
          final totalDamageValue = qty * unitCost;
          final effectiveWorker = selectedWorker ?? customWorkerCtrl.text.trim();

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.broken_image_rounded, color: Colors.red.shade700),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Report Broken Item', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(
                        'Select worker, item broken, and decide if they pay or are forgiven',
                        style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.normal),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (workerNames.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        value: selectedWorker,
                        isExpanded: true,
                        decoration: _fieldDecoration(
                          label: 'Worker Who Broke It',
                          icon: Icons.person_outline,
                        ),
                        items: workerNames
                            .map((w) => DropdownMenuItem<String>(value: w, child: Text(w)))
                            .toList(),
                        onChanged: (val) => setDialogState(() => selectedWorker = val),
                      ),
                    ] else ...[
                      TextField(
                        controller: customWorkerCtrl,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: _fieldDecoration(
                          label: 'Worker Name',
                          hint: 'Enter worker name',
                          icon: Icons.person_outline,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _tablewareItems.map((tw) {
                        final isSelected =
                            objectCtrl.text.trim().toLowerCase() == tw['name'].toString().toLowerCase();
                        return ChoiceChip(
                          label: Text(tw['name'].toString()),
                          selected: isSelected,
                          selectedColor: _accentBlue,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : Colors.black87,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                          onSelected: (_) {
                            setDialogState(() {
                              objectCtrl.text = tw['name'].toString();
                              unitValueCtrl.text = (tw['unitCost'] ?? 0.0).toString();
                              linkedTablewareId = tw['id'].toString();
                              deductFromTableware = true;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: objectCtrl,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: _fieldDecoration(
                        label: 'Broken Object (Plate, Glass, Fork, Spoon, etc.)',
                        hint: 'e.g. Broken Plate or Wine Glass',
                        icon: Icons.restaurant_menu,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: qtyCtrl,
                            onChanged: (_) => setDialogState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(
                              label: 'Quantity Broken',
                              hint: '1',
                              icon: Icons.numbers,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: unitValueCtrl,
                            onChanged: (_) => setDialogState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(
                              label: 'Cost / Value Each (\$)',
                              hint: '0.00',
                              icon: Icons.attach_money,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Worker Responsibility Decision',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'PAY',
                            icon: Icon(Icons.payments_outlined, size: 18),
                            label: Text('Worker Pays'),
                          ),
                          ButtonSegment(
                            value: 'FORGIVEN',
                            icon: Icon(Icons.volunteer_activism_outlined, size: 18),
                            label: Text('Forgiven (Waived)'),
                          ),
                        ],
                        selected: {responsibilityDecision},
                        onSelectionChanged: (sel) {
                          setDialogState(() => responsibilityDecision = sel.first);
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: _primaryBlue,
                      value: deductFromTableware,
                      onChanged: (v) => setDialogState(() => deductFromTableware = v ?? false),
                      title: const Text(
                        'Deduct broken quantity from Tableware stock (if matching item exists)',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      decoration: _fieldDecoration(
                        label: 'Notes / Incident Details (Optional)',
                        hint: 'e.g. Slipped while clearing Table 4',
                        icon: Icons.notes_rounded,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: responsibilityDecision == 'PAY' ? Colors.amber.shade50 : Colors.green.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: responsibilityDecision == 'PAY' ? Colors.amber.shade300 : Colors.green.shade300,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            responsibilityDecision == 'PAY'
                                ? 'Charged to ${effectiveWorker.isEmpty ? 'Worker' : effectiveWorker}:'
                                : '${effectiveWorker.isEmpty ? 'Worker' : effectiveWorker} is FORGIVEN:',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            responsibilityDecision == 'PAY'
                                ? '\$${totalDamageValue.toStringAsFixed(2)}'
                                : '\$0.00 (Waived / Value: \$${totalDamageValue.toStringAsFixed(2)})',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: responsibilityDecision == 'PAY' ? Colors.red.shade800 : Colors.green.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton.icon(
                style: _primaryButtonStyle(backgroundColor: Colors.red.shade700),
                onPressed: () {
                  final workerName = (selectedWorker ?? customWorkerCtrl.text).trim();
                  final itemName = objectCtrl.text.trim();
                  final brokenQty = double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
                  final costEach = double.tryParse(unitValueCtrl.text.trim()) ?? 0.0;

                  if (workerName.isEmpty) {
                    _showSnackBar('Please select or enter the worker who broke the item.', isError: true);
                    return;
                  }
                  if (itemName.isEmpty || brokenQty <= 0) {
                    _showSnackBar('Please enter the broken item and a quantity greater than 0.', isError: true);
                    return;
                  }

                  setState(() {
                    if (deductFromTableware) {
                      final matchIndex = _tablewareItems.indexWhere((tw) =>
                      (linkedTablewareId != null && tw['id'].toString() == linkedTablewareId) ||
                          tw['name'].toString().toLowerCase() == itemName.toLowerCase());
                      if (matchIndex >= 0) {
                        final currentStock =
                            double.tryParse(_tablewareItems[matchIndex]['stock'].toString()) ?? 0.0;
                        _tablewareItems[matchIndex]['stock'] =
                            (currentStock - brokenQty).clamp(0.0, double.infinity);
                      }
                    }

                    _breakageReports.insert(0, {
                      'id': 'brk_${DateTime.now().millisecondsSinceEpoch}',
                      'workerName': workerName,
                      'itemName': itemName,
                      'quantity': brokenQty,
                      'unitCost': costEach,
                      'totalAmount': brokenQty * costEach,
                      'decision': responsibilityDecision,
                      'notes': notesCtrl.text.trim(),
                      'createdAt': DateTime.now(),
                    });
                  });

                  Navigator.pop(ctx);
                  setState(() => _activeSubTab = 'breakage');
                  _showSnackBar(
                    responsibilityDecision == 'PAY'
                        ? 'Logged broken $itemName for $workerName (Charged \$${(brokenQty * costEach).toStringAsFixed(2)}).'
                        : 'Logged broken $itemName for $workerName (Forgiven).',
                  );
                },
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Submit Breakage Report'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _exportCsv(String endpoint) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        _showSnackBar('Could not launch CSV download.', isError: true);
      }
    } catch (e) {
      _showSnackBar('Export failed: $e', isError: true);
    }
  }

  Future<void> _confirmAndDeleteItem(Map<String, dynamic> item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Delete Item?'),
        content: Text(
          'Remove "${item['name']}" from inventory? Any recipes linked to it will also lose this link.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: _primaryButtonStyle(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final success = await ApiService.deleteInventoryItem(item['id']);
      if (success) {
        _showSnackBar('"${item['name']}" deleted.');
        _loadData();
      }
    } catch (e) {
      _showSnackBar('Failed to delete item: $e', isError: true);
    }
  }

  void _showSubRecipeFormulaDialog(Map<String, dynamic> subRecipe) {
    showDialog(
      context: context,
      builder: (ctx) => _SubRecipeFormulaDialog(
        subRecipe: subRecipe,
        rawInventory: _inventory.where((i) => i['is_sub_recipe'] != true && i['id'] != subRecipe['id']).toList(),
        onUpdated: _loadData,
        onCookNow: () {
          Navigator.pop(ctx);
          _showProduceBatchDialog(subRecipe);
        },
      ),
    );
  }

  void _showProduceBatchDialog(Map<String, dynamic> subRecipe) {
    showDialog(
      context: context,
      builder: (ctx) => _ProduceBatchDialog(
        subRecipe: subRecipe,
        onProduced: () {
          _loadData();
          _showSnackBar('Batch produced and raw ingredients deducted!');
        },
      ),
    );
  }

  void _showRestockDialog(Map<String, dynamic> item) {
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final alertCtrl = TextEditingController(text: item['min_stock_alert'].toString());
    final costCtrl = TextEditingController(text: (item['unit_cost'] ?? '0').toString());

    final boxQtyCtrl = TextEditingController(text: '1');
    final boxPriceCtrl = TextEditingController();
    final perBoxCtrl = TextEditingController();
    final sizeEachCtrl = TextEditingController();

    final String baseAbbr = item['abbreviation'] ?? '';
    final List<String> compatibleUnits = _compatibleUnitsFor(baseAbbr);
    String selectedContainerUnit = baseAbbr;
    bool useWeightedAvg = true;
    final bool isSubRecipe = item['is_sub_recipe'] == true;
    String mode = isSubRecipe ? 'set' : 'bulk';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final currentStock = double.tryParse(item['current_stock'].toString()) ?? 0.0;
          final currentUnitCost = double.tryParse((item['unit_cost'] ?? 0.0).toString()) ?? 0.0;

          double addedStock = 0.0;
          double previewTotal = currentStock;
          double effectiveUnitCost = double.tryParse(costCtrl.text.trim()) ?? currentUnitCost;
          double batchUnitCost = 0.0;
          double totalBoxInvoice = 0.0;
          double totalContainers = 0.0;

          if (mode == 'bulk') {
            final boxes = double.tryParse(boxQtyCtrl.text.trim()) ?? 0.0;
            final boxCost = double.tryParse(boxPriceCtrl.text.trim()) ?? 0.0;
            final perBox = double.tryParse(perBoxCtrl.text.trim()) ?? 0.0;
            final sizeEach = double.tryParse(sizeEachCtrl.text.trim()) ?? 0.0;

            final calc = _calculateBulkValues(
              boxes: boxes,
              costPerBox: boxCost,
              containersPerBox: perBox,
              amountPerContainer: sizeEach,
              containerUnit: selectedContainerUnit,
              baseUnit: baseAbbr,
            );

            addedStock = calc['totalBaseStock']!;
            previewTotal = currentStock + addedStock;
            batchUnitCost = calc['unitCost']!;
            totalBoxInvoice = calc['totalCost']!;
            totalContainers = calc['totalContainers']!;

            if (addedStock > 0 && totalBoxInvoice > 0) {
              if (useWeightedAvg && currentStock > 0) {
                effectiveUnitCost =
                    ((currentStock * currentUnitCost) + totalBoxInvoice) / (currentStock + addedStock);
              } else {
                effectiveUnitCost = batchUnitCost;
              }
            } else {
              effectiveUnitCost = currentUnitCost;
            }
          } else if (mode == 'add') {
            addedStock = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
            previewTotal = currentStock + addedStock;
          } else {
            previewTotal = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.inventory_rounded, color: _primaryBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Restock / Adjust: ${item['name']}', style: const TextStyle(fontSize: 18)),
                      Text(
                        'In Stock: $currentStock $baseAbbr  •  Current Cost: \$${currentUnitCost.toStringAsFixed(4)}/$baseAbbr',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.normal),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: [
                          if (!isSubRecipe)
                            const ButtonSegment(
                              value: 'bulk',
                              icon: Icon(Icons.inventory_2_outlined, size: 18),
                              label: Text('Bulk Box / Case'),
                            ),
                          const ButtonSegment(
                            value: 'add',
                            icon: Icon(Icons.add_circle_outline, size: 18),
                            label: Text('Direct Add (+)'),
                          ),
                          const ButtonSegment(
                            value: 'set',
                            icon: Icon(Icons.edit_note, size: 18),
                            label: Text('Exact Audit (=)'),
                          ),
                        ],
                        selected: {mode},
                        onSelectionChanged: (selection) {
                          setDialogState(() => mode = selection.first);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (mode == 'bulk') ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: boxQtyCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: 'Boxes / Cases Bought',
                                hint: 'e.g. 2',
                                icon: Icons.all_inbox_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: boxPriceCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: 'Cost per Box (\$)',
                                hint: 'e.g. 24.00',
                                icon: Icons.attach_money,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: perBoxCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: 'Containers in Box',
                                hint: 'e.g. 4',
                                icon: Icons.grid_view_rounded,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: sizeEachCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: 'Each Contains',
                                hint: 'e.g. 1 or 3.785',
                                icon: Icons.straighten,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 1,
                            child: DropdownButtonFormField<String>(
                              value: selectedContainerUnit,
                              isExpanded: true,
                              decoration: _fieldDecoration(label: 'Unit'),
                              items: compatibleUnits
                                  .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setDialogState(() => selectedContainerUnit = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      if (currentStock > 0 && totalBoxInvoice > 0) ...[
                        const SizedBox(height: 6),
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: _primaryBlue,
                          value: useWeightedAvg,
                          onChanged: (val) => setDialogState(() => useWeightedAvg = val ?? true),
                          title: Text(
                            'Blend with existing stock (Weighted Avg: \$${effectiveUnitCost.toStringAsFixed(4)}/$baseAbbr vs Box Cost: \$${batchUnitCost.toStringAsFixed(4)}/$baseAbbr)',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: amountCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: mode == 'add'
                                    ? 'Quantity Added ($baseAbbr)'
                                    : 'New Total Stock ($baseAbbr)',
                                icon: mode == 'add' ? Icons.add_box_outlined : Icons.fact_check_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: costCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: 'Cost/$baseAbbr (\$)',
                                icon: Icons.attach_money,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: notesCtrl,
                            decoration: _fieldDecoration(
                              label: 'Note / Reason (Optional)',
                              hint: 'e.g. Weekly delivery or end-of-day count',
                              icon: Icons.notes_rounded,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: alertCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(
                              label: 'Min. Alert',
                              icon: Icons.notifications_active_outlined,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _softBlueBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _softBlueBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (mode == 'bulk') ...[
                            Text(
                              'Box Breakdown: ${totalContainers.toStringAsFixed(0)} containers  =  +${addedStock.toStringAsFixed(2)} $baseAbbr  (Invoice: \$${totalBoxInvoice.toStringAsFixed(2)})',
                              style: TextStyle(fontSize: 12, color: _primaryBlue, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 6),
                          ],
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Resulting Stock: ${previewTotal.toStringAsFixed(2)} $baseAbbr',
                                style: TextStyle(fontWeight: FontWeight.bold, color: _primaryBlue, fontSize: 14),
                              ),
                              Text(
                                'Unit Cost: \$${effectiveUnitCost.toStringAsFixed(4)} / $baseAbbr',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade800, fontSize: 14),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton.icon(
                style: _primaryButtonStyle(backgroundColor: Colors.green.shade700),
                onPressed: () async {
                  final newAlert = double.tryParse(alertCtrl.text.trim());

                  if (mode == 'bulk') {
                    if (addedStock <= 0) {
                      _showSnackBar('Please enter valid box and container quantities.', isError: true);
                      return;
                    }
                    final boxes = boxQtyCtrl.text.trim();
                    final perBox = perBoxCtrl.text.trim();
                    final sizeEach = sizeEachCtrl.text.trim();
                    final boxCost = boxPriceCtrl.text.trim();
                    final autoNote =
                        'Bulk: $boxes box(es) × $perBox ($sizeEach $selectedContainerUnit) @ \$$boxCost/box';
                    final finalNote =
                    notesCtrl.text.trim().isEmpty ? autoNote : '${notesCtrl.text.trim()} ($autoNote)';

                    try {
                      await ApiService.updateInventoryStock(
                        item['id'],
                        mode: 'add',
                        amount: double.parse(addedStock.toStringAsFixed(2)),
                        notes: finalNote,
                        minStockAlert: newAlert,
                        unitCost: double.parse(effectiveUnitCost.toStringAsFixed(4)),
                      );
                      if (mounted) Navigator.pop(ctx);
                      _loadData();
                      _showSnackBar('Bulk box delivery added to stock!');
                    } catch (e) {
                      _showSnackBar('Failed to update stock: $e', isError: true);
                    }
                  } else {
                    final val = double.tryParse(amountCtrl.text.trim());
                    if (val == null || (mode == 'add' && val <= 0)) return;
                    final newCost = double.tryParse(costCtrl.text.trim());

                    try {
                      await ApiService.updateInventoryStock(
                        item['id'],
                        mode: mode,
                        amount: val,
                        notes: notesCtrl.text.trim(),
                        minStockAlert: newAlert,
                        unitCost: newCost,
                      );
                      if (mounted) Navigator.pop(ctx);
                      _loadData();
                      _showSnackBar('Stock & unit cost updated!');
                    } catch (e) {
                      _showSnackBar('Failed to update stock: $e', isError: true);
                    }
                  }
                },
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Confirm & Log'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatTimestamp(String? raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      final date = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      final time = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      return '$date $time';
    } catch (_) {
      return raw;
    }
  }

  void _showSnackBar(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red.shade600 : Colors.green.shade600,
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: _cardDecoration(),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accentColor, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: -0.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade400),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubNavigationBar() {
    final totalCharged = _breakageReports
        .where((r) => r['decision'] == 'PAY')
        .fold(0.0, (sum, r) => sum + ((double.tryParse(r['totalAmount'].toString()) ?? 0.0)));
    final forgivenCount = _breakageReports.where((r) => r['decision'] == 'FORGIVEN').length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: _cardDecoration(),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          SegmentedButton<String>(
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: _primaryBlue,
              selectedForegroundColor: Colors.white,
              side: BorderSide(color: _softBlueBorder),
            ),
            segments: [
              const ButtonSegment(
                value: 'stock',
                icon: Icon(Icons.kitchen_rounded, size: 17),
                label: Text('Ingredients & Prep'),
              ),
              ButtonSegment(
                value: 'tableware',
                icon: const Icon(Icons.dining_rounded, size: 17),
                label: Text('Tableware (${_tablewareItems.length})'),
              ),
              ButtonSegment(
                value: 'breakage',
                icon: const Icon(Icons.broken_image_outlined, size: 17),
                label: Text('Breakage Reports (${_breakageReports.length})'),
              ),
            ],
            selected: {_activeSubTab},
            onSelectionChanged: (sel) => setState(() => _activeSubTab = sel.first),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_breakageReports.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _softBlueBorder),
                  ),
                  child: Text(
                    'Charged: \$${totalCharged.toStringAsFixed(2)}  •  Forgiven: $forgivenCount',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primaryBlue),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              ElevatedButton.icon(
                style: _primaryButtonStyle(backgroundColor: Colors.red.shade600),
                onPressed: () => _showReportBrokenDialog(),
                icon: const Icon(Icons.broken_image_rounded, size: 18),
                label: const Text('Report Broken Item', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTablewareTab() {
    final filteredTw = _tablewareItems.where((tw) {
      final name = tw['name'].toString().toLowerCase();
      final matchesSearch =
          _tablewareSearchQuery.isEmpty || name.contains(_tablewareSearchQuery.toLowerCase());
      final matchesCat =
          _tablewareCategoryFilter == 'ALL' || tw['category'].toString() == _tablewareCategoryFilter;
      return matchesSearch && matchesCat;
    }).toList();

    final totalTwUnits = _tablewareItems.fold(
      0.0,
          (sum, tw) => sum + (double.tryParse(tw['stock'].toString()) ?? 0.0),
    );
    final totalTwValue = _tablewareItems.fold(
      0.0,
          (sum, tw) =>
      sum +
          ((double.tryParse(tw['stock'].toString()) ?? 0.0) *
              (double.tryParse(tw['unitCost'].toString()) ?? 0.0)),
    );
    final lowTwCount = _tablewareItems.where((tw) {
      final s = double.tryParse(tw['stock'].toString()) ?? 0.0;
      final a = double.tryParse(tw['minAlert'].toString()) ?? 0.0;
      return s <= 0 || (a > 0 && s <= a);
    }).length;

    const presets = [
      {'name': 'Plates', 'category': 'Plates', 'cost': 4.50},
      {'name': 'Forks', 'category': 'Cutlery', 'cost': 1.20},
      {'name': 'Spoons', 'category': 'Cutlery', 'cost': 1.20},
      {'name': 'Knives', 'category': 'Cutlery', 'cost': 1.40},
      {'name': 'Glasses', 'category': 'Glassware', 'cost': 2.25},
      {'name': 'Coffee Cups', 'category': 'Glassware', 'cost': 2.50},
      {'name': 'Bowls', 'category': 'Plates', 'cost': 3.50},
      {'name': 'Serving Trays', 'category': 'Service', 'cost': 9.00},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildKpiCard(
              title: 'Tableware Types',
              value: '${_tablewareItems.length}',
              subtitle: 'Plates, forks, spoons, glasses & more',
              icon: Icons.dining_rounded,
              accentColor: _primaryBlue,
            ),
            const SizedBox(width: 16),
            _buildKpiCard(
              title: 'Total Pieces in Stock',
              value: totalTwUnits.toStringAsFixed(0),
              subtitle: 'Dining room & bar service items',
              icon: Icons.layers_outlined,
              accentColor: _accentBlue,
            ),
            const SizedBox(width: 16),
            _buildKpiCard(
              title: 'Tableware Value',
              value: '\$${totalTwValue.toStringAsFixed(2)}',
              subtitle: 'Estimated replacement value',
              icon: Icons.monetization_on_outlined,
              accentColor: Colors.blue.shade600,
            ),
            const SizedBox(width: 16),
            _buildKpiCard(
              title: 'Low / Out Tableware',
              value: '$lowTwCount',
              subtitle: lowTwCount > 0 ? 'Needs restock or replacement' : 'All tableware healthy',
              icon: lowTwCount > 0 ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
              accentColor: lowTwCount > 0 ? Colors.red.shade600 : Colors.green.shade600,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Register Restaurant Tableware & Utensils',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Add plates, forks, spoons, knives, glasses, cups, bowls, or trays—or tap a quick preset.',
                style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: presets.map((p) {
                  return ActionChip(
                    avatar: Icon(Icons.add, size: 16, color: _primaryBlue),
                    label: Text(
                      '+ ${p['name']}',
                      style: TextStyle(color: _primaryBlue, fontWeight: FontWeight.w600),
                    ),
                    backgroundColor: _softBlueBg,
                    side: BorderSide(color: _softBlueBorder),
                    onPressed: () => _addTablewareItem(
                      presetName: p['name'] as String,
                      presetCategory: p['category'] as String,
                      presetCost: p['cost'] as double,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _twNameCtrl,
                      decoration: _fieldDecoration(
                        label: 'Item Name',
                        hint: 'e.g. Dessert Plates, Soup Spoons, Wine Glasses',
                        icon: Icons.dining_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _twCategory,
                      isExpanded: true,
                      decoration: _fieldDecoration(label: 'Category', icon: Icons.category_outlined),
                      items: ['Plates', 'Cutlery', 'Glassware', 'Service']
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _twCategory = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _twStockCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: _fieldDecoration(
                        label: 'Initial Qty (pcs)',
                        hint: '24',
                        icon: Icons.numbers,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _twCostCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: _fieldDecoration(
                        label: 'Cost Each (\$)',
                        hint: '2.50',
                        icon: Icons.attach_money,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _twAlertCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: _fieldDecoration(
                        label: 'Low Alert',
                        hint: '10',
                        icon: Icons.notifications_none_rounded,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  style: _primaryButtonStyle(),
                  onPressed: () => _addTablewareItem(),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('Add Tableware Item', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  const Text(
                    'Dining Room & Kitchen Tableware Stock',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 220,
                        height: 40,
                        child: TextField(
                          controller: _tablewareSearchCtrl,
                          onChanged: (v) => setState(() => _tablewareSearchQuery = v),
                          decoration: InputDecoration(
                            hintText: 'Search plates, forks...',
                            prefixIcon: Icon(Icons.search, size: 18, color: _primaryBlue),
                            filled: true,
                            fillColor: _surfaceTint,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: _slateBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: _slateBorder),
                            ),
                          ),
                        ),
                      ),
                      SegmentedButton<String>(
                        style: SegmentedButton.styleFrom(
                          selectedBackgroundColor: _primaryBlue,
                          selectedForegroundColor: Colors.white,
                          side: BorderSide(color: _softBlueBorder),
                        ),
                        segments: const [
                          ButtonSegment(value: 'ALL', label: Text('All')),
                          ButtonSegment(value: 'Plates', label: Text('Plates')),
                          ButtonSegment(value: 'Cutlery', label: Text('Cutlery')),
                          ButtonSegment(value: 'Glassware', label: Text('Glassware')),
                        ],
                        selected: {_tablewareCategoryFilter},
                        onSelectionChanged: (sel) => setState(() => _tablewareCategoryFilter = sel.first),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(_softBlueBg),
                  columns: const [
                    DataColumn(label: Text('Item', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('In Stock', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Unit Cost', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Total Value', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Min. Alert', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: filteredTw.map((tw) {
                    final stock = double.tryParse(tw['stock'].toString()) ?? 0.0;
                    final cost = double.tryParse(tw['unitCost'].toString()) ?? 0.0;
                    final alert = double.tryParse(tw['minAlert'].toString()) ?? 0.0;
                    final isLow = stock <= 0 || (alert > 0 && stock <= alert);

                    return DataRow(
                      cells: [
                        DataCell(Text(tw['name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(tw['category'].toString())),
                        DataCell(
                          Text(
                            '${stock.toStringAsFixed(0)} pcs',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isLow ? Colors.red.shade700 : Colors.green.shade700,
                            ),
                          ),
                        ),
                        DataCell(Text('\$${cost.toStringAsFixed(2)}')),
                        DataCell(
                          Text(
                            '\$${(stock * cost).toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataCell(Text('${alert.toStringAsFixed(0)} pcs')),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ElevatedButton.icon(
                                style: _primaryButtonStyle(backgroundColor: Colors.green.shade600),
                                onPressed: () => _showRestockTablewareDialog(tw),
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('Restock'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red.shade700,
                                  side: BorderSide(color: Colors.red.shade200),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _showReportBrokenDialog(preselectedTableware: tw),
                                icon: const Icon(Icons.broken_image_outlined, size: 16),
                                label: const Text('Report Broken'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBreakageTab() {
    final workerNames = _getWorkerNames();
    final filteredReports = _breakageReports.where((r) {
      final matchesDecision =
          _breakageDecisionFilter == 'ALL' || r['decision'].toString() == _breakageDecisionFilter;
      final matchesWorker =
          _breakageWorkerFilter == 'ALL' || r['workerName'].toString() == _breakageWorkerFilter;
      return matchesDecision && matchesWorker;
    }).toList();

    final totalCharged = _breakageReports
        .where((r) => r['decision'] == 'PAY')
        .fold(0.0, (sum, r) => sum + (double.tryParse(r['totalAmount'].toString()) ?? 0.0));
    final totalForgivenValue = _breakageReports
        .where((r) => r['decision'] == 'FORGIVEN')
        .fold(0.0, (sum, r) => sum + (double.tryParse(r['totalAmount'].toString()) ?? 0.0));
    final payCount = _breakageReports.where((r) => r['decision'] == 'PAY').length;
    final forgivenCount = _breakageReports.where((r) => r['decision'] == 'FORGIVEN').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildKpiCard(
              title: 'Total Breakage Reports',
              value: '${_breakageReports.length}',
              subtitle: '$payCount charged  •  $forgivenCount forgiven',
              icon: Icons.broken_image_rounded,
              accentColor: Colors.red.shade600,
            ),
            const SizedBox(width: 16),
            _buildKpiCard(
              title: 'Amount Worker Pays',
              value: '\$${totalCharged.toStringAsFixed(2)}',
              subtitle: 'Assigned to workers to pay',
              icon: Icons.payments_outlined,
              accentColor: Colors.orange.shade700,
            ),
            const SizedBox(width: 16),
            _buildKpiCard(
              title: 'Forgiven (Waived) Value',
              value: '\$${totalForgivenValue.toStringAsFixed(2)}',
              subtitle: '$forgivenCount incidents forgiven',
              icon: Icons.volunteer_activism_outlined,
              accentColor: Colors.green.shade600,
            ),
            const SizedBox(width: 16),
            _buildKpiCard(
              title: 'Registered Workers',
              value: '${workerNames.length}',
              subtitle: 'Available in breakage selector',
              icon: Icons.groups_outlined,
              accentColor: _primaryBlue,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  const Text(
                    'Broken Items & Worker Responsibility Log',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 210,
                        child: DropdownButtonFormField<String>(
                          value: _breakageWorkerFilter,
                          isExpanded: true,
                          decoration: _fieldDecoration(label: 'Filter Worker'),
                          items: [
                            const DropdownMenuItem(value: 'ALL', child: Text('All Workers')),
                            ...workerNames.map((w) => DropdownMenuItem(value: w, child: Text(w))),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _breakageWorkerFilter = v);
                          },
                        ),
                      ),
                      SegmentedButton<String>(
                        style: SegmentedButton.styleFrom(
                          selectedBackgroundColor: _primaryBlue,
                          selectedForegroundColor: Colors.white,
                          side: BorderSide(color: _softBlueBorder),
                        ),
                        segments: const [
                          ButtonSegment(value: 'ALL', label: Text('All')),
                          ButtonSegment(value: 'PAY', label: Text('Pays')),
                          ButtonSegment(value: 'FORGIVEN', label: Text('Forgiven')),
                        ],
                        selected: {_breakageDecisionFilter},
                        onSelectionChanged: (sel) => setState(() => _breakageDecisionFilter = sel.first),
                      ),
                      ElevatedButton.icon(
                        style: _primaryButtonStyle(backgroundColor: Colors.red.shade600),
                        onPressed: () => _showReportBrokenDialog(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Report Broken Item'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (filteredReports.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: Text(
                      'No breakage reports yet. Tap "Report Broken Item" to log a broken plate, glass, fork, or spoon.',
                      style: TextStyle(color: Colors.blueGrey.shade600),
                    ),
                  ),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(_softBlueBg),
                    columns: const [
                      DataColumn(label: Text('Date & Time', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Worker', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Broken Object', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Value', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Decision', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Notes', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Toggle', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: filteredReports.map((r) {
                      final isPay = r['decision'] == 'PAY';
                      final qty = double.tryParse(r['quantity'].toString()) ?? 0.0;
                      final total = double.tryParse(r['totalAmount'].toString()) ?? 0.0;
                      final dt = r['createdAt'] is DateTime
                          ? _formatTimestamp((r['createdAt'] as DateTime).toIso8601String())
                          : '';

                      return DataRow(
                        cells: [
                          DataCell(Text(dt)),
                          DataCell(Text(r['workerName'].toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(Text(r['itemName'].toString())),
                          DataCell(Text(qty.toStringAsFixed(0))),
                          DataCell(Text('\$${total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isPay ? Colors.red.shade50 : Colors.green.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isPay ? Colors.red.shade200 : Colors.green.shade200,
                                ),
                              ),
                              child: Text(
                                isPay ? 'WORKER PAYS' : 'FORGIVEN',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isPay ? Colors.red.shade800 : Colors.green.shade800,
                                ),
                              ),
                            ),
                          ),
                          DataCell(Text((r['notes'] ?? '').toString().isEmpty ? '—' : r['notes'].toString())),
                          DataCell(
                            TextButton(
                              style: TextButton.styleFrom(foregroundColor: _primaryBlue),
                              onPressed: () {
                                setState(() {
                                  r['decision'] = isPay ? 'FORGIVEN' : 'PAY';
                                });
                              },
                              child: Text(isPay ? 'Mark Forgiven' : 'Mark Pay'),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: _primaryBlue));
    }

    double totalStockValuation = 0.0;
    int outOfStockCount = 0;
    int subRecipeCount = 0;
    final List<dynamic> lowStockItems = [];

    for (final item in _inventory) {
      final stock = double.tryParse(item['current_stock'].toString()) ?? 0.0;
      final alert = double.tryParse(item['min_stock_alert'].toString()) ?? 0.0;
      final unitCost = double.tryParse((item['unit_cost'] ?? 0.0).toString()) ?? 0.0;

      if (item['is_sub_recipe'] == true) subRecipeCount++;
      totalStockValuation += stock * unitCost;

      if (stock <= 0) {
        outOfStockCount++;
        lowStockItems.add(item);
      } else if (alert > 0 && stock <= alert) {
        lowStockItems.add(item);
      }
    }

    final filteredInventory = _inventory.where((item) {
      final name = (item['name'] ?? '').toString().toLowerCase();
      final matchesQuery = _searchQuery.isEmpty || name.contains(_searchQuery.toLowerCase());
      if (!matchesQuery) return false;

      final stock = double.tryParse(item['current_stock'].toString()) ?? 0.0;
      final alert = double.tryParse(item['min_stock_alert'].toString()) ?? 0.0;

      if (_stockFilter == 'LOW') return stock <= 0 || (alert > 0 && stock <= alert);
      if (_stockFilter == 'PREP') return item['is_sub_recipe'] == true;
      return true;
    }).toList();

    final String baseAbbr = _getSelectedBaseAbbr();
    final List<String> compatibleUnits = baseAbbr.isNotEmpty ? _compatibleUnitsFor(baseAbbr) : <String>[];
    final String activeContainerUnit =
    (compatibleUnits.contains(_bulkContainerUnit) && _bulkContainerUnit != null)
        ? _bulkContainerUnit!
        : baseAbbr;

    final bulkPreview = (_registerMode == 'bulk' && baseAbbr.isNotEmpty)
        ? _calculateBulkValues(
      boxes: double.tryParse(_boxCountCtrl.text.trim()) ?? 0.0,
      costPerBox: double.tryParse(_boxCostCtrl.text.trim()) ?? 0.0,
      containersPerBox: double.tryParse(_containersPerBoxCtrl.text.trim()) ?? 0.0,
      amountPerContainer: double.tryParse(_amountPerContainerCtrl.text.trim()) ?? 0.0,
      containerUnit: activeContainerUnit,
      baseUnit: baseAbbr,
    )
        : null;

    return Container(
      color: _surfaceTint,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSubNavigationBar(),
            const SizedBox(height: 20),
            if (_activeSubTab == 'tableware') ...[
              _buildTablewareTab(),
            ] else if (_activeSubTab == 'breakage') ...[
              _buildBreakageTab(),
            ] else ...[
              Row(
                children: [
                  _buildKpiCard(
                    title: 'Inventory Items',
                    value: '${_inventory.length}',
                    subtitle: '$subRecipeCount prep sub-recipes',
                    icon: Icons.kitchen_rounded,
                    accentColor: _primaryBlue,
                  ),
                  const SizedBox(width: 16),
                  _buildKpiCard(
                    title: 'Total Stock Value',
                    value: '\$${totalStockValuation.toStringAsFixed(2)}',
                    subtitle: 'Raw & prepared on-hand',
                    icon: Icons.account_balance_wallet_rounded,
                    accentColor: _accentBlue,
                  ),
                  const SizedBox(width: 16),
                  _buildKpiCard(
                    title: 'Low / Out of Stock',
                    value: '${lowStockItems.length}',
                    subtitle: outOfStockCount > 0 ? '$outOfStockCount completely out' : 'All thresholds healthy',
                    icon: lowStockItems.isNotEmpty ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                    accentColor: lowStockItems.isNotEmpty ? Colors.red.shade600 : Colors.green.shade600,
                  ),
                  const SizedBox(width: 16),
                  _buildKpiCard(
                    title: 'Recent Movements',
                    value: '${_logs.length}',
                    subtitle: 'Restocks, preps & audits',
                    icon: Icons.history_rounded,
                    accentColor: Colors.blue.shade600,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (lowStockItems.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.orange.shade300, width: 1.4),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Action Required: ${lowStockItems.length} ${lowStockItems.length == 1 ? 'item needs' : 'items need'} restocking or prep',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.orange.shade900),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: lowStockItems.map((item) {
                                final bool isSub = item['is_sub_recipe'] == true;
                                return ActionChip(
                                  avatar: Icon(
                                    isSub ? Icons.soup_kitchen : Icons.add_circle,
                                    size: 16,
                                    color: isSub ? _primaryBlue : Colors.red.shade700,
                                  ),
                                  label: Text(
                                    '${item['name']} (${item['current_stock']} ${item['abbreviation']} left)${isSub ? ' — Cook Batch' : ''}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: isSub ? _primaryBlue : Colors.red.shade800,
                                      fontSize: 12,
                                    ),
                                  ),
                                  backgroundColor: Colors.white,
                                  side: BorderSide(color: isSub ? _softBlueBorder : Colors.red.shade200),
                                  onPressed: () => isSub ? _showProduceBatchDialog(item) : _showRestockDialog(item),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Container(
                padding: const EdgeInsets.all(22),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: _softBlueBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                _registerMode == 'prep' ? Icons.soup_kitchen_rounded : Icons.add_business_rounded,
                                color: _primaryBlue,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _registerMode == 'prep'
                                      ? 'Create Prep / Sub-Recipe (Sauce, Dressing, Dough)'
                                      : 'Register New Raw Ingredient',
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  _registerMode == 'prep'
                                      ? 'Define batch yield, link raw ingredients, and cook batches to replenish stock'
                                      : 'Define how recipes deduct this item and enter initial stock & supplier cost',
                                  style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
                                ),
                              ],
                            ),
                          ],
                        ),
                        SegmentedButton<String>(
                          style: SegmentedButton.styleFrom(
                            selectedBackgroundColor: _primaryBlue,
                            selectedForegroundColor: Colors.white,
                            side: BorderSide(color: _softBlueBorder),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: 'single',
                              icon: Icon(Icons.straighten, size: 16),
                              label: Text('Single Entry'),
                            ),
                            ButtonSegment(
                              value: 'bulk',
                              icon: Icon(Icons.inventory_2_outlined, size: 16),
                              label: Text('Bulk Box / Case'),
                            ),
                            ButtonSegment(
                              value: 'prep',
                              icon: Icon(Icons.soup_kitchen_outlined, size: 16),
                              label: Text('Prep / Sub-Recipe'),
                            ),
                          ],
                          selected: {_registerMode},
                          onSelectionChanged: (sel) {
                            setState(() {
                              _registerMode = sel.first;
                              if (_registerMode == 'bulk' && baseAbbr.isNotEmpty) {
                                _bulkContainerUnit = baseAbbr;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _nameCtrl,
                            decoration: _fieldDecoration(
                              label: _registerMode == 'prep' ? 'Sub-Recipe Name' : 'Ingredient Name',
                              hint: _registerMode == 'prep'
                                  ? 'e.g. Spaghetti Sauce or House Dressing'
                                  : 'e.g. Whole Milk or Burger Patty',
                              icon: Icons.label_outline,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<int>(
                            value: _selectedUnitId,
                            isExpanded: true,
                            decoration: _fieldDecoration(
                              label: 'Recipe Tracking Unit',
                              icon: Icons.scale_outlined,
                            ),
                            items: _units.map<DropdownMenuItem<int>>((u) {
                              return DropdownMenuItem<int>(
                                value: u['id'],
                                child: Text('${u['name']} (${u['abbreviation']})', overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() {
                                _selectedUnitId = val;
                                _bulkContainerUnit = _getSelectedBaseAbbr();
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 1,
                          child: TextField(
                            controller: _alertCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(
                              label: baseAbbr.isEmpty ? 'Low-Stock Alert' : 'Low Alert ($baseAbbr)',
                              hint: 'e.g. 500',
                              icon: Icons.notifications_none_rounded,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_registerMode == 'single') ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _stockCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: baseAbbr.isEmpty ? 'Initial Stock' : 'Initial Stock ($baseAbbr)',
                                hint: 'e.g. 5000',
                                icon: Icons.inventory_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _costCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: _fieldDecoration(
                                label: baseAbbr.isEmpty ? 'Cost / Unit (\$)' : 'Cost / $baseAbbr (\$)',
                                hint: 'e.g. 0.015',
                                icon: Icons.attach_money_rounded,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else if (_registerMode == 'bulk') ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _softBlueBg.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _softBlueBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.calculate_outlined, size: 17, color: _primaryBlue),
                                const SizedBox(width: 6),
                                Text(
                                  'Bulk Box / Case Breakdown',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _primaryBlue),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _boxCountCtrl,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: _fieldDecoration(
                                      label: 'Boxes Bought',
                                      hint: '1',
                                      icon: Icons.all_inbox_outlined,
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                  child: Text('@', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _boxCostCtrl,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: _fieldDecoration(
                                      label: 'Cost per Box (\$)',
                                      hint: '20.00',
                                      icon: Icons.attach_money,
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                  child: Text('×', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _containersPerBoxCtrl,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: _fieldDecoration(
                                      label: 'Containers / Box',
                                      hint: '4',
                                      icon: Icons.grid_view_rounded,
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                  child: Text('×', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _amountPerContainerCtrl,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: _fieldDecoration(
                                      label: 'Each Contains',
                                      hint: '1 or 3.785',
                                      icon: Icons.straighten,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: compatibleUnits.isEmpty ? null : activeContainerUnit,
                                    isExpanded: true,
                                    decoration: _fieldDecoration(label: 'Container Unit'),
                                    items: compatibleUnits
                                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                        .toList(),
                                    onChanged: (val) => setState(() => _bulkContainerUnit = val),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (baseAbbr.isEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.amber.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline, size: 17, color: Colors.amber.shade900),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Select a Recipe Tracking Unit above (e.g. ml, g, pcs) to calculate exact stock & unit cost.',
                                      style: TextStyle(fontSize: 12, color: Colors.amber.shade900, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              )
                            else if (bulkPreview != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: _softBlueBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: _softBlueBorder),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Total Containers: ${bulkPreview['totalContainers']!.toStringAsFixed(0)}   •   Cost / Container: \$${bulkPreview['costPerContainer']!.toStringAsFixed(2)}',
                                      style: TextStyle(color: _primaryBlue, fontSize: 13, fontWeight: FontWeight.w500),
                                    ),
                                    Text(
                                      'Initial Stock: ${bulkPreview['totalBaseStock']!.toStringAsFixed(2)} $baseAbbr   •   Unit Cost: \$${bulkPreview['unitCost']!.toStringAsFixed(4)} / $baseAbbr',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _softBlueBg.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _softBlueBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _yieldQtyCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: _fieldDecoration(
                                  label: baseAbbr.isEmpty
                                      ? '1 Batch Produces (Yield)'
                                      : '1 Batch Produces ($baseAbbr)',
                                  hint: 'e.g. 2500',
                                  icon: Icons.blender_outlined,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 3,
                              child: Row(
                                children: [
                                  Icon(Icons.auto_awesome, color: _primaryBlue, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'After clicking "Create & Open Formula", you will select the raw ingredients used in 1 batch and cook your first batch.',
                                      style: TextStyle(fontSize: 12.5, color: _primaryBlue),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        style: _primaryButtonStyle(),
                        onPressed: _addInventoryItem,
                        icon: Icon(_registerMode == 'prep' ? Icons.soup_kitchen : Icons.add_circle_outline, size: 19),
                        label: Text(
                          _registerMode == 'prep' ? 'Create & Open Formula' : 'Add to Inventory',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Current Stock Levels', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: _softBlueBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${filteredInventory.length} items',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primaryBlue),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              width: 220,
                              height: 40,
                              child: TextField(
                                controller: _searchCtrl,
                                onChanged: (val) => setState(() => _searchQuery = val),
                                decoration: InputDecoration(
                                  hintText: 'Search ingredient...',
                                  prefixIcon: Icon(Icons.search, size: 18, color: _primaryBlue),
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                      : null,
                                  filled: true,
                                  fillColor: _surfaceTint,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(color: _slateBorder),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(color: _slateBorder),
                                  ),
                                ),
                              ),
                            ),
                            SegmentedButton<String>(
                              style: SegmentedButton.styleFrom(
                                selectedBackgroundColor: _primaryBlue,
                                selectedForegroundColor: Colors.white,
                                side: BorderSide(color: _softBlueBorder),
                              ),
                              segments: const [
                                ButtonSegment(value: 'ALL', label: Text('All')),
                                ButtonSegment(value: 'LOW', label: Text('Low / Out')),
                                ButtonSegment(value: 'PREP', label: Text('Prep Recipes')),
                              ],
                              selected: {_stockFilter},
                              onSelectionChanged: (sel) => setState(() => _stockFilter = sel.first),
                            ),
                            ElevatedButton.icon(
                              style: _primaryButtonStyle(),
                              onPressed: () => _exportCsv('/inventory/export'),
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: const Text('Export Stock CSV'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (filteredInventory.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Text(
                            _inventory.isEmpty
                                ? 'No inventory items registered yet. Add your first ingredient or sub-recipe above.'
                                : 'No items match your current search or filter.',
                            style: TextStyle(color: Colors.blueGrey.shade600),
                          ),
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minWidth: constraints.maxWidth),
                              child: DataTable(
                                headingRowColor: WidgetStateProperty.all(_softBlueBg),
                                columnSpacing: 24,
                                dataRowMinHeight: 58,
                                dataRowMaxHeight: 68,
                                columns: const [
                                  DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Ingredient / Sub-Recipe', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Current Stock', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Cost / Unit', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Stock Value', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Min. Alert', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                                ],
                                rows: filteredInventory.map((item) {
                                  final double stock = double.tryParse(item['current_stock'].toString()) ?? 0.0;
                                  final double alert = double.tryParse(item['min_stock_alert'].toString()) ?? 0.0;
                                  final double unitCost = double.tryParse((item['unit_cost'] ?? 0.0).toString()) ?? 0.0;
                                  final double stockValue = stock * unitCost;
                                  final bool isSub = item['is_sub_recipe'] == true;
                                  final double yieldQty = double.tryParse((item['yield_quantity'] ?? 1.0).toString()) ?? 1.0;
                                  final bool isOut = stock <= 0;
                                  final bool isLow = !isOut && alert > 0 && stock <= alert;

                                  Color badgeBg = Colors.green.shade50;
                                  Color badgeText = Colors.green.shade800;
                                  Color barColor = Colors.green.shade600;
                                  String statusLabel = 'IN STOCK';

                                  if (isOut) {
                                    badgeBg = Colors.red.shade100;
                                    badgeText = Colors.red.shade900;
                                    barColor = Colors.red.shade600;
                                    statusLabel = isSub ? 'NEEDS PREP' : 'OUT OF STOCK';
                                  } else if (isLow) {
                                    badgeBg = Colors.orange.shade100;
                                    badgeText = Colors.orange.shade900;
                                    barColor = Colors.orange.shade600;
                                    statusLabel = 'LOW STOCK';
                                  }

                                  final double progressRatio = isOut
                                      ? 0.0
                                      : (alert > 0 ? (stock / (alert * 2)).clamp(0.08, 1.0) : 1.0);

                                  return DataRow(
                                    color: (isOut || isLow)
                                        ? WidgetStateProperty.all(Colors.orange.shade50.withValues(alpha: 0.45))
                                        : null,
                                    cells: [
                                      DataCell(
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(12)),
                                          child: Text(
                                            statusLabel,
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: badgeText),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  item['name'],
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                                ),
                                                if (isSub) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: _softBlueBg,
                                                      borderRadius: BorderRadius.circular(6),
                                                      border: Border.all(color: _softBlueBorder),
                                                    ),
                                                    child: Text(
                                                      'PREP RECIPE',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                        color: _primaryBlue,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            if (isSub)
                                              Text(
                                                'Batch Yield: $yieldQty ${item['abbreviation']}  •  Can cook: ${item['max_batches'] ?? 0} batches',
                                                style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade500),
                                              ),
                                          ],
                                        ),
                                      ),
                                      DataCell(
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '$stock ${item['abbreviation']}',
                                              style: TextStyle(
                                                color: barColor,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            SizedBox(
                                              width: 90,
                                              height: 5,
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(4),
                                                child: LinearProgressIndicator(
                                                  value: progressRatio,
                                                  backgroundColor: _slateBorder,
                                                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      DataCell(Text('\$${unitCost.toStringAsFixed(4)} / ${item['abbreviation']}')),
                                      DataCell(
                                        Text(
                                          '\$${stockValue.toStringAsFixed(2)}',
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      DataCell(Text(alert > 0 ? '$alert ${item['abbreviation']}' : '—')),
                                      DataCell(
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isSub) ...[
                                              ElevatedButton.icon(
                                                style: _primaryButtonStyle(backgroundColor: _primaryBlue),
                                                onPressed: () => _showProduceBatchDialog(item),
                                                icon: const Icon(Icons.soup_kitchen, size: 16),
                                                label: const Text('Cook Batch'),
                                              ),
                                              const SizedBox(width: 6),
                                              OutlinedButton.icon(
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: _primaryBlue,
                                                  side: BorderSide(color: _softBlueBorder),
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                ),
                                                onPressed: () => _showSubRecipeFormulaDialog(item),
                                                icon: const Icon(Icons.list_alt, size: 16),
                                                label: const Text('Formula'),
                                              ),
                                            ] else ...[
                                              ElevatedButton.icon(
                                                style: _primaryButtonStyle(
                                                  backgroundColor: (isOut || isLow) ? Colors.red.shade600 : Colors.green.shade600,
                                                ),
                                                onPressed: () => _showRestockDialog(item),
                                                icon: const Icon(Icons.add_box_outlined, size: 16),
                                                label: const Text('Restock / Adjust'),
                                              ),
                                            ],
                                            const SizedBox(width: 4),
                                            IconButton(
                                              tooltip: 'Delete Item',
                                              icon: Icon(Icons.delete_outline, color: Colors.red.shade600),
                                              onPressed: () => _confirmAndDeleteItem(item),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Restock, Prep & Adjustment History',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: _softBlueBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Last ${_logs.length}',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _primaryBlue),
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          style: _primaryButtonStyle(),
                          onPressed: () => _exportCsv('/inventory/logs/export'),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Export History CSV'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_logs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'No inventory movements recorded yet.',
                            style: TextStyle(color: Colors.blueGrey.shade600),
                          ),
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minWidth: constraints.maxWidth),
                              child: DataTable(
                                headingRowColor: WidgetStateProperty.all(_softBlueBg),
                                columnSpacing: 28,
                                columns: const [
                                  DataColumn(label: Text('Date & Time', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Ingredient / Prep', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Type', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Change', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Stock Before -> After', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Notes', style: TextStyle(fontWeight: FontWeight.bold))),
                                ],
                                rows: _logs.map((log) {
                                  final double change = double.tryParse(log['change_amount'].toString()) ?? 0.0;
                                  final bool isPositive = change >= 0;
                                  final String abbr = log['abbreviation'] ?? '';
                                  final String type = log['action_type'] ?? 'RESTOCK';

                                  Color typeBg = _softBlueBg;
                                  Color typeFg = _primaryBlue;
                                  if (type == 'RESTOCK') {
                                    typeBg = Colors.green.shade50;
                                    typeFg = Colors.green.shade800;
                                  } else if (type == 'PREP_PRODUCED') {
                                    typeBg = _softBlueBg;
                                    typeFg = _primaryBlue;
                                  } else if (type == 'PREP_USED') {
                                    typeBg = Colors.orange.shade50;
                                    typeFg = Colors.orange.shade900;
                                  }

                                  return DataRow(cells: [
                                    DataCell(Text(_formatTimestamp(log['created_at']?.toString()))),
                                    DataCell(Text(log['item_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600))),
                                    DataCell(
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: typeBg,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          type,
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: typeFg),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        '${isPositive ? '+' : ''}$change $abbr',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isPositive ? Colors.green.shade700 : Colors.red.shade600,
                                        ),
                                      ),
                                    ),
                                    DataCell(Text('${log['previous_stock']} $abbr  →  ${log['new_stock']} $abbr')),
                                    DataCell(Text((log['notes'] ?? '').toString().isEmpty ? '—' : log['notes'])),
                                  ]);
                                }).toList(),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubRecipeFormulaDialog extends StatefulWidget {
  final Map<String, dynamic> subRecipe;
  final List<dynamic> rawInventory;
  final VoidCallback onUpdated;
  final VoidCallback onCookNow;

  const _SubRecipeFormulaDialog({
    required this.subRecipe,
    required this.rawInventory,
    required this.onUpdated,
    required this.onCookNow,
  });

  @override
  State<_SubRecipeFormulaDialog> createState() => _SubRecipeFormulaDialogState();
}

class _SubRecipeFormulaDialogState extends State<_SubRecipeFormulaDialog> {
  bool _loading = true;
  List<dynamic> _formulaItems = [];
  int? _selectedRawId;
  final TextEditingController _qtyCtrl = TextEditingController();
  late TextEditingController _yieldCtrl;

  String get _abbr => widget.subRecipe['abbreviation'] ?? '';

  @override
  void initState() {
    super.initState();
    _yieldCtrl = TextEditingController(text: (widget.subRecipe['yield_quantity'] ?? '1').toString());
    _loadFormula();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _yieldCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFormula() async {
    setState(() => _loading = true);
    try {
      final items = await ApiService.fetchSubRecipe(widget.subRecipe['id']);
      if (!mounted) return;
      setState(() {
        _formulaItems = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _addRawIngredient() async {
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
    if (_selectedRawId == null || qty <= 0) return;

    try {
      await ApiService.addSubRecipeIngredient(widget.subRecipe['id'], _selectedRawId!, qty);
      _qtyCtrl.clear();
      setState(() => _selectedRawId = null);
      await _loadFormula();
      widget.onUpdated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _removeRawIngredient(int rowId) async {
    try {
      await ApiService.removeSubRecipeIngredient(rowId);
      await _loadFormula();
      widget.onUpdated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _saveYield() async {
    final newYield = double.tryParse(_yieldCtrl.text.trim()) ?? 0.0;
    if (newYield <= 0) return;

    try {
      await ApiService.updateSubRecipeYield(widget.subRecipe['id'], newYield);
      widget.onUpdated();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Batch yield & unit cost updated!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double yieldQty = double.tryParse(_yieldCtrl.text.trim()) ?? 1.0;
    final double totalBatchCost = _formulaItems.fold(0.0, (sum, r) {
      final qty = double.tryParse(r['quantity_required'].toString()) ?? 0.0;
      final cost = double.tryParse((r['unit_cost'] ?? 0.0).toString()) ?? 0.0;
      return sum + (qty * cost);
    });
    final double unitCost = yieldQty > 0 ? totalBatchCost / yieldQty : 0.0;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.soup_kitchen_rounded, color: Colors.blue.shade800),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Sub-Recipe Formula: ${widget.subRecipe['name']}', style: const TextStyle(fontSize: 18)),
          ),
        ],
      ),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 180,
                      child: TextField(
                        controller: _yieldCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Batch Yield ($_abbr)',
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      ),
                      onPressed: _saveYield,
                      child: const Text('Save Yield'),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '1 Batch Cost: \$${totalBatchCost.toStringAsFixed(2)}',
                          style: TextStyle(fontSize: 12, color: Colors.blue.shade900, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Resulting Cost: \$${unitCost.toStringAsFixed(4)} / $_abbr',
                          style: TextStyle(fontSize: 14, color: Colors.green.shade700, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Raw Ingredients Required for 1 Batch',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int>(
                      value: _selectedRawId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Raw Ingredient',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: widget.rawInventory.map<DropdownMenuItem<int>>((inv) {
                        final cost = double.tryParse((inv['unit_cost'] ?? 0.0).toString()) ?? 0.0;
                        return DropdownMenuItem<int>(
                          value: inv['id'],
                          child: Text(
                            '${inv['name']} (\$${cost.toStringAsFixed(4)}/${inv['abbreviation']})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedRawId = val),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Qty per Batch',
                        hintText: 'e.g. 2000',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                    onPressed: _addRawIngredient,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 200,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _formulaItems.isEmpty
                    ? Center(
                  child: Text(
                    'No raw ingredients added yet. Add ingredients above.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
                    : ListView.separated(
                  itemCount: _formulaItems.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, i) {
                    final r = _formulaItems[i];
                    final qty = double.tryParse(r['quantity_required'].toString()) ?? 0.0;
                    final cost = double.tryParse((r['unit_cost'] ?? 0.0).toString()) ?? 0.0;
                    final lineCost = qty * cost;

                    return ListTile(
                      dense: true,
                      title: Text(r['ingredient_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '$qty ${r['abbreviation']} × \$${cost.toStringAsFixed(4)}   (In stock: ${r['current_stock']} ${r['abbreviation']})',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '\$${lineCost.toStringAsFixed(2)}',
                            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            onPressed: () => _removeRawIngredient(r['id']),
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
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        if (_formulaItems.isNotEmpty)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade800,
              foregroundColor: Colors.white,
            ),
            onPressed: widget.onCookNow,
            icon: const Icon(Icons.soup_kitchen, size: 18),
            label: const Text('Cook Batch Now'),
          ),
      ],
    );
  }
}

class _ProduceBatchDialog extends StatefulWidget {
  final Map<String, dynamic> subRecipe;
  final VoidCallback onProduced;

  const _ProduceBatchDialog({
    required this.subRecipe,
    required this.onProduced,
  });

  @override
  State<_ProduceBatchDialog> createState() => _ProduceBatchDialogState();
}

class _ProduceBatchDialogState extends State<_ProduceBatchDialog> {
  bool _loading = true;
  bool _submitting = false;
  List<dynamic> _formulaItems = [];
  final TextEditingController _batchesCtrl = TextEditingController(text: '1');
  final TextEditingController _notesCtrl = TextEditingController();

  String get _abbr => widget.subRecipe['abbreviation'] ?? '';
  double get _yieldPerBatch => double.tryParse((widget.subRecipe['yield_quantity'] ?? 1.0).toString()) ?? 1.0;

  @override
  void initState() {
    super.initState();
    _loadFormula();
  }

  @override
  void dispose() {
    _batchesCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFormula() async {
    try {
      final items = await ApiService.fetchSubRecipe(widget.subRecipe['id']);
      if (!mounted) return;
      setState(() {
        _formulaItems = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _submitProduce() async {
    final batches = double.tryParse(_batchesCtrl.text.trim()) ?? 0.0;
    if (batches <= 0) return;

    setState(() => _submitting = true);
    try {
      await ApiService.produceSubRecipeBatch(
        widget.subRecipe['id'],
        batches: batches,
        notes: _notesCtrl.text.trim(),
      );
      if (mounted) Navigator.pop(context);
      widget.onProduced();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red.shade600),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double batches = double.tryParse(_batchesCtrl.text.trim()) ?? 0.0;
    final double totalProduced = batches * _yieldPerBatch;
    bool hasShortage = false;

    for (final r in _formulaItems) {
      final needed = (double.tryParse(r['quantity_required'].toString()) ?? 0.0) * batches;
      final available = double.tryParse(r['current_stock'].toString()) ?? 0.0;
      if (available < needed) hasShortage = true;
    }

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.soup_kitchen_rounded, color: Colors.blue.shade800),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cook / Prep Batch: ${widget.subRecipe['name']}', style: const TextStyle(fontSize: 18)),
                Text(
                  '1 Batch = $_yieldPerBatch $_abbr   •   Current Stock: ${widget.subRecipe['current_stock']} $_abbr',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.normal),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: _loading
            ? const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _batchesCtrl,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Batches to Cook',
                        hintText: 'e.g. 1 or 2',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _notesCtrl,
                      decoration: InputDecoration(
                        labelText: 'Prep Note / Chef (Optional)',
                        hintText: 'e.g. Morning prep by Carlos',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Raw Ingredients to be Deducted:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),
              if (_formulaItems.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('No raw ingredients in formula yet. Click "Formula" first to add ingredients.'),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: _formulaItems.map((r) {
                      final needed = (double.tryParse(r['quantity_required'].toString()) ?? 0.0) * batches;
                      final available = double.tryParse(r['current_stock'].toString()) ?? 0.0;
                      final enough = available >= needed;

                      return ListTile(
                        dense: true,
                        leading: Icon(
                          enough ? Icons.check_circle : Icons.error,
                          color: enough ? Colors.green.shade600 : Colors.red.shade600,
                          size: 20,
                        ),
                        title: Text(r['ingredient_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Available in stock: $available ${r['abbreviation']}'),
                        trailing: Text(
                          '-${needed.toStringAsFixed(2)} ${r['abbreviation']}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: enough ? Colors.red.shade600 : Colors.red.shade800,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: hasShortage ? Colors.red.shade50 : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: hasShortage ? Colors.red.shade200 : Colors.blue.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      hasShortage
                          ? 'Not enough raw ingredients in stock!'
                          : 'Prepared Yield Added: +${totalProduced.toStringAsFixed(2)} $_abbr',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: hasShortage ? Colors.red.shade900 : Colors.blue.shade900,
                      ),
                    ),
                    if (!hasShortage)
                      Text(
                        'New Total: ${((double.tryParse(widget.subRecipe['current_stock'].toString()) ?? 0.0) + totalProduced).toStringAsFixed(2)} $_abbr',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade700),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue.shade800,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
          onPressed: (_submitting || _formulaItems.isEmpty || hasShortage || batches <= 0) ? null : _submitProduce,
          icon: const Icon(Icons.soup_kitchen, size: 18),
          label: Text(_submitting ? 'Cooking...' : 'Confirm & Deduct Raw Stock'),
        ),
      ],
    );
  }
}