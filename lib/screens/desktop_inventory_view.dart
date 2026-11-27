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
  bool _isLoading = true;
  List<dynamic> _inventory = [];
  List<dynamic> _units = [];
  List<dynamic> _logs = [];

  // Search & Filter State
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _stockFilter = 'ALL'; // 'ALL', 'LOW', 'PREP'

  // Register Mode: 'single', 'bulk', 'prep'
  String _registerMode = 'single';

  // Common Register Controllers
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
      prefixIcon: icon != null ? Icon(icon, size: 19, color: Colors.blueGrey.shade600) : null,
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.blue.shade700, width: 1.6),
      ),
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

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final units = await ApiService.fetchUnits();
      final inventory = await ApiService.fetchInventory();
      final logs = await ApiService.fetchInventoryLogs();
      if (!mounted) return;
      setState(() {
        _units = units;
        _inventory = inventory;
        _logs = logs;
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
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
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

  // --- SUB-RECIPE FORMULA DIALOG (DEFINE RAW INGREDIENTS + BATCH YIELD) ---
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

  // --- PRODUCE / COOK BATCH DIALOG ---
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
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.inventory_rounded, color: Colors.green.shade800),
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
                        gradient: LinearGradient(
                          colors: [Colors.blue.shade50, Colors.teal.shade50],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (mode == 'bulk') ...[
                            Text(
                              'Box Breakdown: ${totalContainers.toStringAsFixed(0)} containers  =  +${addedStock.toStringAsFixed(2)} $baseAbbr  (Invoice: \$${totalBoxInvoice.toStringAsFixed(2)})',
                              style: TextStyle(fontSize: 12, color: Colors.blue.shade900, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 6),
                          ],
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Resulting Stock: ${previewTotal.toStringAsFixed(2)} $baseAbbr',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade900, fontSize: 14),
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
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
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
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
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accentColor.withOpacity(0.1),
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
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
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
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());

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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 0. TOP KPI SUMMARY CARDS
          Row(
            children: [
              _buildKpiCard(
                title: 'Inventory Items',
                value: '${_inventory.length}',
                subtitle: '$subRecipeCount prep sub-recipes',
                icon: Icons.kitchen_rounded,
                accentColor: Colors.blue.shade700,
              ),
              const SizedBox(width: 16),
              _buildKpiCard(
                title: 'Total Stock Value',
                value: '\$${totalStockValuation.toStringAsFixed(2)}',
                subtitle: 'Raw & prepared on-hand',
                icon: Icons.account_balance_wallet_rounded,
                accentColor: Colors.teal.shade700,
              ),
              const SizedBox(width: 16),
              _buildKpiCard(
                title: 'Low / Out of Stock',
                value: '${lowStockItems.length}',
                subtitle: outOfStockCount > 0 ? '$outOfStockCount completely out' : 'All thresholds healthy',
                icon: lowStockItems.isNotEmpty ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                accentColor: lowStockItems.isNotEmpty ? Colors.red.shade700 : Colors.green.shade700,
              ),
              const SizedBox(width: 16),
              _buildKpiCard(
                title: 'Recent Movements',
                value: '${_logs.length}',
                subtitle: 'Restocks, preps & audits',
                icon: Icons.history_rounded,
                accentColor: Colors.indigo.shade600,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 1. LOW-STOCK ALERT BANNER WITH QUICK ACTION CHIPS
          if (lowStockItems.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.red.shade200, width: 1.5),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.red.shade100, borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.warning_amber_rounded, color: Colors.red.shade800, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Action Required: ${lowStockItems.length} ${lowStockItems.length == 1 ? 'item needs' : 'items need'} restocking or prep',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.red.shade900),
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
                                color: isSub ? Colors.deepPurple.shade700 : Colors.red.shade800,
                              ),
                              label: Text(
                                '${item['name']} (${item['current_stock']} ${item['abbreviation']} left)${isSub ? ' — Cook Batch' : ''}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: isSub ? Colors.deepPurple.shade900 : Colors.red.shade900,
                                  fontSize: 12,
                                ),
                              ),
                              backgroundColor: Colors.white,
                              side: BorderSide(color: isSub ? Colors.deepPurple.shade200 : Colors.red.shade300),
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

          // 2. REGISTER NEW INGREDIENT OR PREP SUB-RECIPE CARD
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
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
                            color: _registerMode == 'prep' ? Colors.deepPurple.shade50 : Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _registerMode == 'prep' ? Icons.soup_kitchen_rounded : Icons.add_business_rounded,
                            color: _registerMode == 'prep' ? Colors.deepPurple.shade700 : Colors.blue.shade800,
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
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SegmentedButton<String>(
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

                // TOP ROW: Name, Tracking Unit, Low-Stock Alert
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
                      color: Colors.blueGrey.shade50.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blueGrey.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calculate_outlined, size: 17, color: Colors.blue.shade800),
                            const SizedBox(width: 6),
                            Text(
                              'Bulk Box / Case Breakdown',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.blue.shade900),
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
                              gradient: LinearGradient(
                                colors: [Colors.blue.shade50, Colors.green.shade50],
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total Containers: ${bulkPreview['totalContainers']!.toStringAsFixed(0)}   •   Cost / Container: \$${bulkPreview['costPerContainer']!.toStringAsFixed(2)}',
                                  style: TextStyle(color: Colors.blue.shade900, fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                                Text(
                                  'Initial Stock: ${bulkPreview['totalBaseStock']!.toStringAsFixed(2)} $baseAbbr   •   Unit Cost: \$${bulkPreview['unitCost']!.toStringAsFixed(4)} / $baseAbbr',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade800,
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
                  // PREP / SUB-RECIPE YIELD INPUT
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.shade50.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.deepPurple.shade100),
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
                              Icon(Icons.auto_awesome, color: Colors.deepPurple.shade700, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'After clicking "Create & Open Formula", you will select the raw ingredients used in 1 batch and cook your first batch.',
                                  style: TextStyle(fontSize: 12.5, color: Colors.deepPurple.shade900),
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
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _registerMode == 'prep' ? Colors.deepPurple.shade700 : Colors.blue.shade800,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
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

          // 3. CURRENT STOCK LEVELS (FULL-WIDTH CARD WITH SEARCH, FILTER & PREP ACTIONS)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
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
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${filteredInventory.length} items',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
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
                              prefixIcon: const Icon(Icons.search, size: 18),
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
                              fillColor: Colors.grey.shade50,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                            ),
                          ),
                        ),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'ALL', label: Text('All')),
                            ButtonSegment(value: 'LOW', label: Text('Low / Out')),
                            ButtonSegment(value: 'PREP', label: Text('Prep Recipes')),
                          ],
                          selected: {_stockFilter},
                          onSelectionChanged: (sel) => setState(() => _stockFilter = sel.first),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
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
                        style: TextStyle(color: Colors.grey.shade600),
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
                            headingRowColor: WidgetStateProperty.all(Colors.grey.shade50),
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
                                barColor = Colors.red.shade700;
                                statusLabel = isSub ? 'NEEDS PREP' : 'OUT OF STOCK';
                              } else if (isLow) {
                                badgeBg = Colors.orange.shade100;
                                badgeText = Colors.orange.shade900;
                                barColor = Colors.orange.shade700;
                                statusLabel = 'LOW STOCK';
                              }

                              final double progressRatio = isOut
                                  ? 0.0
                                  : (alert > 0 ? (stock / (alert * 2)).clamp(0.08, 1.0) : 1.0);

                              return DataRow(
                                color: (isOut || isLow) ? WidgetStateProperty.all(Colors.red.shade50.withOpacity(0.4)) : null,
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
                                                  color: Colors.deepPurple.shade100,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  'PREP RECIPE',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.deepPurple.shade900,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (isSub)
                                          Text(
                                            'Batch Yield: $yieldQty ${item['abbreviation']}  •  Can cook: ${item['max_batches'] ?? 0} batches',
                                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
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
                                              backgroundColor: Colors.grey.shade200,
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
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.deepPurple.shade700,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                            onPressed: () => _showProduceBatchDialog(item),
                                            icon: const Icon(Icons.soup_kitchen, size: 16),
                                            label: const Text('Cook Batch'),
                                          ),
                                          const SizedBox(width: 6),
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.deepPurple.shade800,
                                              side: BorderSide(color: Colors.deepPurple.shade300),
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                            onPressed: () => _showSubRecipeFormulaDialog(item),
                                            icon: const Icon(Icons.list_alt, size: 16),
                                            label: const Text('Formula'),
                                          ),
                                        ] else ...[
                                          ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: (isOut || isLow) ? Colors.red.shade700 : Colors.green.shade700,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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

          // 4. RESTOCK & ADJUSTMENT HISTORY (FULL-WIDTH CARD)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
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
                            color: Colors.indigo.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Last ${_logs.length}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.indigo.shade700),
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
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
                        style: TextStyle(color: Colors.grey.shade600),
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
                            headingRowColor: WidgetStateProperty.all(Colors.grey.shade50),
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

                              Color typeBg = Colors.blue.shade50;
                              Color typeFg = Colors.blue.shade800;
                              if (type == 'RESTOCK') {
                                typeBg = Colors.green.shade50;
                                typeFg = Colors.green.shade800;
                              } else if (type == 'PREP_PRODUCED') {
                                typeBg = Colors.deepPurple.shade50;
                                typeFg = Colors.deepPurple.shade800;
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
                                      color: isPositive ? Colors.green.shade700 : Colors.red.shade700,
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
      ),
    );
  }
}

// ============================================================================
// DIALOG 1: SUB-RECIPE FORMULA BUILDER (DEFINE RAW INGREDIENTS & YIELD)
// ============================================================================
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
            decoration: BoxDecoration(color: Colors.deepPurple.shade50, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.soup_kitchen_rounded, color: Colors.deepPurple.shade700),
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
              // BATCH YIELD & COST SUMMARY BAR
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.deepPurple.shade200),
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
                        backgroundColor: Colors.deepPurple.shade700,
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
                          style: TextStyle(fontSize: 12, color: Colors.deepPurple.shade900, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Resulting Cost: \$${unitCost.toStringAsFixed(4)} / $_abbr',
                          style: TextStyle(fontSize: 14, color: Colors.green.shade800, fontWeight: FontWeight.bold),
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
                      backgroundColor: Colors.green.shade700,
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
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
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
              backgroundColor: Colors.deepPurple.shade700,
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

// ============================================================================
// DIALOG 2: PRODUCE / COOK BATCH DIALOG (DEDUCT RAW STOCK -> ADD PREP STOCK)
// ============================================================================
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
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red.shade700),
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
            decoration: BoxDecoration(color: Colors.deepPurple.shade50, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.soup_kitchen_rounded, color: Colors.deepPurple.shade700),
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
                          color: enough ? Colors.green.shade700 : Colors.red.shade700,
                          size: 20,
                        ),
                        title: Text(r['ingredient_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Available in stock: $available ${r['abbreviation']}'),
                        trailing: Text(
                          '-${needed.toStringAsFixed(2)} ${r['abbreviation']}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: enough ? Colors.red.shade700 : Colors.red.shade900,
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
                  color: hasShortage ? Colors.red.shade50 : Colors.deepPurple.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: hasShortage ? Colors.red.shade200 : Colors.deepPurple.shade200),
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
                        color: hasShortage ? Colors.red.shade900 : Colors.deepPurple.shade900,
                      ),
                    ),
                    if (!hasShortage)
                      Text(
                        'New Total: ${((double.tryParse(widget.subRecipe['current_stock'].toString()) ?? 0.0) + totalProduced).toStringAsFixed(2)} $_abbr',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade800),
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
            backgroundColor: Colors.deepPurple.shade700,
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