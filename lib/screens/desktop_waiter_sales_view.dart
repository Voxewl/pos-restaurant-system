import 'package:flutter/material.dart';
import '../services/api_service.dart';

class _WaiterChallenge {
  final String id;
  final String itemName;
  final String categoryType; // 'Food', 'Drink', or 'Dessert'
  final int targetQty;

  _WaiterChallenge({
    required this.id,
    required this.itemName,
    required this.categoryType,
    required this.targetQty,
  });
}

class DesktopWaiterSalesView extends StatefulWidget {
  const DesktopWaiterSalesView({super.key});

  @override
  State<DesktopWaiterSalesView> createState() => _DesktopWaiterSalesViewState();
}

class _DesktopWaiterSalesViewState extends State<DesktopWaiterSalesView> {
  // Sub-navigation index: 0 = Sales & Performance, 1 = Waiter Challenges
  int _selectedSubTab = 0;

  // --- SALES & STAFF STATE ---
  List<dynamic> _waiterReports = [];
  bool _isLoading = true;
  String _selectedPeriod = 'day'; // 'day', 'week', 'month', 'year', 'custom'
  DateTime? _customDate;

  // --- CHALLENGES STATE (EMPTY ON STARTUP) ---
  List<dynamic> _menuItems = [];
  final List<_WaiterChallenge> _challenges = [];
  final Map<String, Map<String, int>> _waiterChallengeProgress = {};

  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _inkPrimary = Color(0xFF0F172A);
  static const Color _inkSecondary = Color(0xFF475569);
  static const Color _accentDark = Color(0xFF1E293B);
  static const Color _borderSoft = Color(0xFFE2E8F0);

  @override
  void initState() {
    super.initState();
    _fetchWaiterReports();
    _loadMenuForChallenges();
  }

  Future<void> _loadMenuForChallenges() async {
    try {
      final menu = await ApiService.fetchMenu();
      if (mounted && menu is List) {
        setState(() {
          _menuItems = menu;
        });
      }
    } catch (_) {
      // Fallback to manual entry if menu fails to load
    }
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String get _periodLabel {
    switch (_selectedPeriod) {
      case 'day':
        return 'Today';
      case 'week':
        return 'This Week';
      case 'month':
        return 'This Month';
      case 'year':
        return 'This Year';
      case 'custom':
        return _customDate != null ? _formatDate(_customDate!) : 'Custom Date';
      default:
        return 'Today';
    }
  }

  Future<void> _fetchWaiterReports() async {
    setState(() => _isLoading = true);
    try {
      final reports = await ApiService.fetchWaiterReports(
        period: _selectedPeriod,
        customDate: _customDate != null ? _formatDate(_customDate!) : null,
      );
      if (!mounted) return;
      setState(() {
        _waiterReports = reports;
        for (final w in reports) {
          final name = (w['display_name'] ?? w['waiter_name'] ?? '').toString();
          if (name.isNotEmpty) {
            _waiterChallengeProgress.putIfAbsent(name, () => {});
          }
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading waiter reports: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _pickSpecificDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? now,
      firstDate: DateTime(2024),
      lastDate: now,
    );
    if (picked != null) {
      setState(() {
        _selectedPeriod = 'custom';
        _customDate = picked;
      });
      _fetchWaiterReports();
    }
  }

  // --- ADD WAITER DIALOG ---
  void _showAddWaiterDialog() {
    final fullNameCtrl = TextEditingController();
    final displayNameCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    bool isSaving = false;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _borderSoft),
          ),
          title: const Row(
            children: [
              Icon(Icons.person_add_alt_1_rounded, color: _accentDark, size: 22),
              SizedBox(width: 10),
              Text(
                'Add New Waiter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _inkPrimary,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (errorMsg != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      errorMsg!,
                      style: TextStyle(color: Colors.red.shade800, fontSize: 13),
                    ),
                  ),
                TextField(
                  controller: fullNameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    hintText: 'e.g., Carlos Mendoza',
                    filled: true,
                    fillColor: _bgSlate,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: displayNameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Display Name (POS & Tickets)',
                    hintText: 'e.g., Carlos',
                    filled: true,
                    fillColor: _bgSlate,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: '4-Digit Login PIN',
                    hintText: 'e.g., 4321',
                    filled: true,
                    fillColor: _bgSlate,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentDark,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                final fullName = fullNameCtrl.text.trim();
                final displayName = displayNameCtrl.text.trim();
                final pin = pinCtrl.text.trim();

                if (fullName.isEmpty ||
                    displayName.isEmpty ||
                    pin.length != 4 ||
                    int.tryParse(pin) == null) {
                  setDialogState(() {
                    errorMsg =
                    'Enter full name, display name, and a 4-digit numeric PIN.';
                  });
                  return;
                }

                setDialogState(() {
                  isSaving = true;
                  errorMsg = null;
                });

                final res = await ApiService.createWaiter(
                  fullName: fullName,
                  displayName: displayName,
                  pin: pin,
                );

                if (!ctx.mounted) return;
                if (res['success'] == true) {
                  Navigator.pop(ctx);
                  _fetchWaiterReports();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Waiter "$displayName" added.'),
                      backgroundColor: Colors.green.shade700,
                    ),
                  );
                } else {
                  setDialogState(() {
                    isSaving = false;
                    errorMsg =
                        res['error']?.toString() ?? 'Failed to add waiter';
                  });
                }
              },
              child: Text(isSaving ? 'Saving...' : 'Create Waiter'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(
      String label,
      String value, {
        Color valueColor = _inkPrimary,
      }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgSlate,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: _inkSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  bool _isDrinkCategory(Map<String, dynamic> item) {
    final cat = (item['category_name'] ?? '').toString().toLowerCase();
    final name =
    (item['item_name'] ?? item['name'] ?? '').toString().toLowerCase();
    return cat.contains('drink') ||
        cat.contains('beverage') ||
        cat.contains('cocktail') ||
        cat.contains('bar') ||
        cat.contains('soda') ||
        cat.contains('beer') ||
        cat.contains('wine') ||
        cat.contains('coffee') ||
        name.contains('beer') ||
        name.contains('margarita') ||
        name.contains('soda') ||
        name.contains('coffee');
  }

  void _showSoldItemsDrillDownDialog({
    required String waiterName,
    required String filterLabel, // 'Food', 'Drinks', or 'All Sold'
    required List<dynamic> items,
  }) {
    double sectionRevenue = 0;
    int sectionQty = 0;
    for (final raw in items) {
      final map = Map<String, dynamic>.from(raw as Map);
      sectionQty += int.tryParse((map['total_qty'] ?? 0).toString()) ?? 0;
      sectionRevenue +=
          double.tryParse((map['item_revenue'] ?? 0).toString()) ?? 0.0;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _borderSoft),
        ),
        title: Row(
          children: [
            Icon(
              filterLabel == 'Drinks'
                  ? Icons.local_bar_rounded
                  : filterLabel == 'Food'
                  ? Icons.restaurant_rounded
                  : Icons.receipt_long_rounded,
              color: _accentDark,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$waiterName — $filterLabel Sold ($_periodLabel)',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _inkPrimary,
                    ),
                  ),
                  Text(
                    '$sectionQty units sold  •  \$${sectionRevenue.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: _inkSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: items.isEmpty
              ? Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _bgSlate,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderSoft),
            ),
            child: Center(
              child: Text(
                'No $filterLabel items recorded for $_periodLabel.',
                style: const TextStyle(color: _inkSecondary),
              ),
            ),
          )
              : Container(
            decoration: BoxDecoration(
              border: Border.all(color: _borderSoft),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, idx) {
                  final item =
                  Map<String, dynamic>.from(items[idx] as Map);
                  final int qty =
                      int.tryParse((item['total_qty'] ?? 0).toString()) ??
                          0;
                  final double rev = double.tryParse(
                      (item['item_revenue'] ?? 0).toString()) ??
                      0.0;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      (item['item_name'] ?? 'Item').toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _inkPrimary,
                      ),
                    ),
                    subtitle: Text(
                      (item['category_name'] ?? 'General').toString(),
                      style: const TextStyle(
                        fontSize: 12,
                        color: _inkSecondary,
                      ),
                    ),
                    trailing: Text(
                      '$qty sold  •  \$${rev.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // --- WAITER DETAILS & PIN DIALOG ---
  Future<void> _showWaiterDetailsDialog(Map<String, dynamic> waiter) async {
    final String displayName =
    (waiter['display_name'] ?? waiter['waiter_name'] ?? 'Unknown').toString();
    final String fullName = (waiter['full_name'] ?? displayName).toString();
    final String pin = (waiter['pin'] ?? '----').toString();
    final int? waiterId = waiter['id'] is int
        ? waiter['id']
        : int.tryParse(waiter['id']?.toString() ?? '');

    bool showPin = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _borderSoft),
          ),
          title: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFE0E7FF),
                child: Text(
                  displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                    Text(
                      fullName,
                      style: const TextStyle(
                        fontSize: 13,
                        color: _inkSecondary,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              if (waiterId != null)
                IconButton(
                  tooltip: 'Delete Waiter',
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.red.shade600,
                  ),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: ctx,
                      builder: (c) => AlertDialog(
                        backgroundColor: Colors.white,
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        title: const Text('Remove Waiter?'),
                        content: Text(
                          'Delete $displayName ($fullName) from staff accounts?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      try {
                        await ApiService.deleteWaiter(waiterId);
                        if (ctx.mounted) Navigator.pop(ctx);
                        _fetchWaiterReports();
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('$e'),
                              backgroundColor: Colors.red.shade700,
                            ),
                          );
                        }
                      }
                    }
                  },
                ),
            ],
          ),
          content: SizedBox(
            width: 510,
            child: FutureBuilder<Map<String, dynamic>>(
            future: ApiService.fetchWaiterDetails(
              displayName,
              period: _selectedPeriod,
              customDate:
              _customDate != null ? _formatDate(_customDate!) : null,
            ),
            builder: (context, snapshot) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // PIN Bar
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _bgSlate,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _borderSoft),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            size: 18,
                            color: _inkSecondary,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Login PIN:',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _inkSecondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            showPin ? pin : '••••',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.5,
                              color: _inkPrimary,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: showPin ? 'Hide PIN' : 'Show PIN',
                            icon: Icon(
                              showPin
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 20,
                              color: _inkSecondary,
                            ),
                            onPressed: () =>
                                setDialogState(() => showPin = !showPin),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (snapshot.connectionState == ConnectionState.waiting)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (snapshot.hasError)
                      Text(
                        'Could not load item breakdown: ${snapshot.error}',
                        style: TextStyle(color: Colors.red.shade700),
                      )
                    else ...[
                        Builder(
                          builder: (_) {
                            final data = snapshot.data ?? {};
                            final summary = Map<String, dynamic>.from(
                              (data['summary'] as Map?) ?? {},
                            );
                            final List<dynamic> items =
                                (data['items'] as List?) ?? [];

                            final double rev = double.tryParse(
                                (summary['total_revenue'] ?? 0)
                                    .toString()) ??
                                0.0;
                            final double avg = double.tryParse(
                                (summary['avg_ticket'] ?? 0).toString()) ??
                                0.0;
                            final int canceledCount = int.tryParse(
                                (summary['canceled_items'] ??
                                    summary['canceled_orders'] ??
                                    data['canceled_count'] ??
                                    waiter['canceled_items'] ??
                                    waiter['canceled_orders'] ??
                                    0)
                                    .toString()) ??
                                0;

                            // Separate items into Food vs Drinks
                            final List<dynamic> drinkItems = [];
                            final List<dynamic> foodItems = [];
                            int foodTotalQty = 0;
                            int drinkTotalQty = 0;
                            Map<String, dynamic>? topFood;
                            Map<String, dynamic>? topDrink;
                            int maxFoodQty = -1;
                            int maxDrinkQty = -1;

                            for (final raw in items) {
                              final item =
                              Map<String, dynamic>.from(raw as Map);
                              final int qty = int.tryParse(
                                  (item['total_qty'] ?? 0).toString()) ??
                                  0;
                              if (_isDrinkCategory(item)) {
                                drinkItems.add(item);
                                drinkTotalQty += qty;
                                if (qty > maxDrinkQty) {
                                  maxDrinkQty = qty;
                                  topDrink = item;
                                }
                              } else {
                                foodItems.add(item);
                                foodTotalQty += qty;
                                if (qty > maxFoodQty) {
                                  maxFoodQty = qty;
                                  topFood = item;
                                }
                              }
                            }

                            final String topFoodName = topFood != null
                                ? '${topFood['item_name']} ($maxFoodQty)'
                                : 'None';
                            final String topDrinkName = topDrink != null
                                ? '${topDrink['item_name']} ($maxDrinkQty)'
                                : 'None';

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Row 1: Closed Orders, Revenue, Avg Ticket, Canceled
                                Row(
                                  children: [
                                    Expanded(
                                      child: _miniStat(
                                        'Closed Orders',
                                        '${summary['closed_orders'] ?? 0}',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _miniStat(
                                        'Revenue',
                                        '\$${rev.toStringAsFixed(2)}',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _miniStat(
                                        'Avg Ticket',
                                        '\$${avg.toStringAsFixed(2)}',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _miniStat(
                                        'Canceled',
                                        '$canceledCount',
                                        valueColor: canceledCount > 0
                                            ? Colors.red.shade700
                                            : _inkPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),

                                // Clickable Top Food & Top Drink Buttons
                                Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () =>
                                            _showSoldItemsDrillDownDialog(
                                              waiterName: displayName,
                                              filterLabel: 'Food',
                                              items: foodItems,
                                            ),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFF7ED),
                                            borderRadius:
                                            BorderRadius.circular(10),
                                            border: Border.all(
                                              color: const Color(0xFFFED7AA),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.restaurant_rounded,
                                                size: 18,
                                                color: Color(0xFFC2410C),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                                  children: [
                                                    const Text(
                                                      'Top Food (Tap for all)',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                        FontWeight.w600,
                                                        color:
                                                        Color(0xFF9A3412),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      topFoodName,
                                                      overflow:
                                                      TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                        FontWeight.w700,
                                                        color: _inkPrimary,
                                                      ),
                                                    ),
                                                    Text(
                                                      '$foodTotalQty food sold',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: _inkSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const Icon(
                                                Icons.chevron_right_rounded,
                                                size: 18,
                                                color: Color(0xFF9A3412),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () =>
                                            _showSoldItemsDrillDownDialog(
                                              waiterName: displayName,
                                              filterLabel: 'Drinks',
                                              items: drinkItems,
                                            ),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEFF6FF),
                                            borderRadius:
                                            BorderRadius.circular(10),
                                            border: Border.all(
                                              color: const Color(0xFFBFDBFE),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.local_bar_rounded,
                                                size: 18,
                                                color: Color(0xFF1D4ED8),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                                  children: [
                                                    const Text(
                                                      'Top Drink (Tap for all)',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                        FontWeight.w600,
                                                        color:
                                                        Color(0xFF1E40AF),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      topDrinkName,
                                                      overflow:
                                                      TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                        FontWeight.w700,
                                                        color: _inkPrimary,
                                                      ),
                                                    ),
                                                    Text(
                                                      '$drinkTotalQty drinks sold',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: _inkSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const Icon(
                                                Icons.chevron_right_rounded,
                                                size: 18,
                                                color: Color(0xFF1E40AF),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // All Sold Items List (also clickable for full day breakdown)
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Sold Items ($_periodLabel)',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: _inkPrimary,
                                        ),
                                      ),
                                    ),
                                    if (items.isNotEmpty)
                                      TextButton(
                                        onPressed: () =>
                                            _showSoldItemsDrillDownDialog(
                                              waiterName: displayName,
                                              filterLabel: 'All Sold',
                                              items: items,
                                            ),
                                        child: const Text('View Full Day'),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                if (items.isEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: _bgSlate,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: _borderSoft),
                                    ),
                                    child: Text(
                                      'No closed sales items recorded for $_periodLabel.',
                                      style:
                                      const TextStyle(color: _inkSecondary),
                                    ),
                                  )
                                else
                                  Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(color: _borderSoft),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: ConstrainedBox(
                                      constraints:
                                      const BoxConstraints(maxHeight: 200),
                                      child: ListView.separated(
                                        shrinkWrap: true,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        itemCount: items.length,
                                        separatorBuilder: (_, __) =>
                                        const Divider(height: 1),
                                        itemBuilder: (_, idx) {
                                          final item = items[idx];
                                          final double itemRev =
                                              double.tryParse(
                                                  (item['item_revenue'] ??
                                                      0)
                                                      .toString()) ??
                                                  0.0;
                                          return ListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            title: Text(
                                              item['item_name'] ?? 'Item',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: _inkPrimary,
                                              ),
                                            ),
                                            subtitle: Text(
                                              item['category_name'] ??
                                                  'General',
                                              style: const TextStyle(
                                                color: _inkSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                            trailing: Text(
                                              '${item['total_qty']} sold • \$${itemRev.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: _inkPrimary,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                  ],
                ),
              );
            },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  // --- CREATE CHALLENGE DIALOG (SEARCHABLE ITEM + TARGET QTY) ---
  String _inferCategoryType(String itemName) {
    final lower = itemName.toLowerCase();
    for (final m in _menuItems) {
      final name = (m['item_name'] ?? m['name'] ?? '').toString().toLowerCase();
      if (name == lower) {
        final cat = (m['category_name'] ?? '').toString().toLowerCase();
        if (cat.contains('drink') ||
            cat.contains('bev') ||
            cat.contains('cocktail') ||
            cat.contains('bar')) {
          return 'Drink';
        }
        if (cat.contains('dessert') ||
            cat.contains('postre') ||
            cat.contains('sweet')) {
          return 'Dessert';
        }
        return 'Food';
      }
    }
    if (lower.contains('beer') ||
        lower.contains('margarita') ||
        lower.contains('wine') ||
        lower.contains('soda') ||
        lower.contains('drink') ||
        lower.contains('coffee')) {
      return 'Drink';
    }
    if (lower.contains('cake') ||
        lower.contains('ice cream') ||
        lower.contains('flan') ||
        lower.contains('dessert')) {
      return 'Dessert';
    }
    return 'Food';
  }

  void _showCreateChallengeDialog() {
    final TextEditingController itemCtrl = TextEditingController();
    final TextEditingController targetCtrl = TextEditingController(text: '10');
    String selectedType = 'Food';

    final List<String> menuNames = _menuItems
        .map((m) => (m['item_name'] ?? m['name'] ?? '').toString())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _borderSoft),
          ),
          title: const Row(
            children: [
              Icon(Icons.emoji_events_outlined, color: _accentDark, size: 22),
              SizedBox(width: 10),
              Text(
                'Create Daily Waiter Challenge',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _inkPrimary,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 430,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownMenu<String>(
                  controller: itemCtrl,
                  expandedInsets: EdgeInsets.zero,
                  enableFilter: true,
                  requestFocusOnTap: true,
                  label: const Text('Food / Drink / Dessert to Sell'),
                  hintText: 'Select from menu or type item...',
                  inputDecorationTheme: InputDecorationTheme(
                    filled: true,
                    fillColor: _bgSlate,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  dropdownMenuEntries: menuNames
                      .map(
                        (name) => DropdownMenuEntry<String>(
                      value: name,
                      label: name,
                    ),
                  )
                      .toList(),
                  onSelected: (val) {
                    if (val != null) {
                      setDialogState(() {
                        selectedType = _inferCategoryType(val);
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                const Text(
                  'Category Type',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['Food', 'Drink', 'Dessert'].map((type) {
                    final style = _categoryStyle(type);
                    final isSelected = selectedType == type;
                    return ChoiceChip(
                      avatar: Icon(
                        style.icon,
                        size: 16,
                        color: isSelected ? Colors.white : style.color,
                      ),
                      label: Text(type),
                      selected: isSelected,
                      selectedColor: _accentDark,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : _inkPrimary,
                      ),
                      onSelected: (_) =>
                          setDialogState(() => selectedType = type),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Target Quantity to Sell (100% Goal)',
                    hintText: 'e.g., 10',
                    filled: true,
                    fillColor: _bgSlate,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentDark,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                final itemName = itemCtrl.text.trim();
                final target = int.tryParse(targetCtrl.text.trim()) ?? 0;
                if (itemName.isEmpty || target <= 0) return;

                setState(() {
                  _challenges.add(
                    _WaiterChallenge(
                      id: 'c_${DateTime.now().millisecondsSinceEpoch}',
                      itemName: itemName,
                      categoryType: selectedType,
                      targetQty: target,
                    ),
                  );
                });
                Navigator.pop(ctx);
              },
              child: const Text('Add Challenge'),
            ),
          ],
        ),
      ),
    );
  }

  void _adjustChallengeSold(String waiterName, String challengeId, int delta) {
    setState(() {
      final map = _waiterChallengeProgress.putIfAbsent(waiterName, () => {});
      final current = map[challengeId] ?? 0;
      final next = (current + delta).clamp(0, 999);
      map[challengeId] = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bgSlate,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- SUB-NAVIGATION BAR (ONLY IN THIS VIEW) ---
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: _borderSoft)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _bgSlate,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderSoft),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _subNavTab(
                        index: 0,
                        icon: Icons.bar_chart_rounded,
                        label: 'Sales & Performance',
                      ),
                      const SizedBox(width: 6),
                      _subNavTab(
                        index: 1,
                        icon: Icons.emoji_events_outlined,
                        label: 'Waiter Challenges',
                        badgeCount: _challenges.length,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _selectedSubTab == 0
                ? _buildSalesAndPerformanceView()
                : _buildChallengesView(),
          ),
        ],
      ),
    );
  }

  Widget _subNavTab({
    required int index,
    required IconData icon,
    required String label,
    int? badgeCount,
  }) {
    final bool isSelected = _selectedSubTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedSubTab = index),
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _accentDark : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.white : _inkSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: isSelected ? Colors.white : _inkSecondary,
              ),
            ),
            if (badgeCount != null && badgeCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : _inkPrimary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 0: SALES & PERFORMANCE
  // ===========================================================================
  Widget _buildSalesAndPerformanceView() {
    double totalRevenue = 0;
    int totalClosed = 0;
    int totalActive = 0;

    for (final r in _waiterReports) {
      totalRevenue +=
          double.tryParse((r['total_sales'] ?? 0).toString()) ?? 0.0;
      totalClosed += int.tryParse(
          (r['tables_closed_today'] ?? r['tables_closed'] ?? 0)
              .toString()) ??
          0;
      totalActive += int.tryParse((r['active_tables'] ?? 0).toString()) ?? 0;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Staff & Sales Performance',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Period: $_periodLabel  •  Click any waiter to view PIN, top items, and table history',
                      style: const TextStyle(fontSize: 13, color: _inkSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderSoft),
                ),
                child: IconButton(
                  tooltip: 'Refresh',
                  onPressed: _fetchWaiterReports,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 20,
                    color: _inkSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentDark,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _showAddWaiterDialog,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text(
                  'Add Waiter',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Period Filter Pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _periodChip('day', 'Today'),
              _periodChip('week', 'Week'),
              _periodChip('month', 'Month'),
              _periodChip('year', 'Year'),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor:
                  _selectedPeriod == 'custom' ? _accentDark : Colors.white,
                  foregroundColor:
                  _selectedPeriod == 'custom' ? Colors.white : _inkPrimary,
                  side: BorderSide(
                    color:
                    _selectedPeriod == 'custom' ? _accentDark : _borderSoft,
                  ),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _pickSpecificDate,
                icon: const Icon(Icons.calendar_today_rounded, size: 15),
                label: Text(
                  _selectedPeriod == 'custom' && _customDate != null
                      ? _formatDate(_customDate!)
                      : 'Specific Day',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // KPI Cards Row
          Row(
            children: [
              Expanded(
                child: _kpiCard(
                  icon: Icons.attach_money_rounded,
                  iconBg: const Color(0xFFDCFCE7),
                  iconColor: const Color(0xFF15803D),
                  title: 'Total Revenue ($_periodLabel)',
                  value: '\$${totalRevenue.toStringAsFixed(2)}',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _kpiCard(
                  icon: Icons.check_circle_outline_rounded,
                  iconBg: const Color(0xFFDBEAFE),
                  iconColor: const Color(0xFF1D4ED8),
                  title: 'Tables Closed',
                  value: '$totalClosed',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _kpiCard(
                  icon: Icons.table_restaurant_outlined,
                  iconBg: const Color(0xFFFFEDD5),
                  iconColor: const Color(0xFFC2410C),
                  title: 'Currently Active Tables',
                  value: '$totalActive',
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Waiter Table Card
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _borderSoft),
            ),
            child: _isLoading
                ? const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
                : _waiterReports.isEmpty
                ? const Padding(
              padding: EdgeInsets.all(48),
              child: Center(
                child: Text(
                  'No waiters found. Click "Add Waiter" to create a staff account.',
                  style: TextStyle(color: _inkSecondary),
                ),
              ),
            )
                : Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFAFBFD),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Waiter',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: _inkSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Full Name',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: _inkSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Active Tables',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: _inkSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Tables Closed',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: _inkSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Total Sales',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: _inkSecondary,
                          ),
                        ),
                      ),
                      SizedBox(width: 24),
                    ],
                  ),
                ),
                const Divider(height: 1, color: _borderSoft),
                ..._waiterReports.asMap().entries.map((entry) {
                  final int index = entry.key;
                  final w = entry.value;
                  final bool isLast =
                      index == _waiterReports.length - 1;
                  final String displayName = (w['display_name'] ??
                      w['waiter_name'] ??
                      'Unknown')
                      .toString();
                  final String fullName =
                  (w['full_name'] ?? displayName).toString();
                  final int active = int.tryParse(
                      (w['active_tables'] ?? 0).toString()) ??
                      0;
                  final int closed = int.tryParse(
                      (w['tables_closed_today'] ??
                          w['tables_closed'] ??
                          0)
                          .toString()) ??
                      0;
                  final double sales = double.tryParse(
                      (w['total_sales'] ?? 0).toString()) ??
                      0.0;

                  return InkWell(
                    onTap: () => _showWaiterDetailsDialog(
                      Map<String, dynamic>.from(w),
                    ),
                    borderRadius: isLast
                        ? const BorderRadius.vertical(
                      bottom: Radius.circular(14),
                    )
                        : BorderRadius.zero,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        border: isLast
                            ? null
                            : const Border(
                          bottom: BorderSide(
                            color: Color(0xFFF1F5F9),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundColor:
                                  const Color(0xFFE0E7FF),
                                  child: Text(
                                    displayName.isNotEmpty
                                        ? displayName[0].toUpperCase()
                                        : '?',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1E3A8A),
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: _inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              fullName,
                              style: const TextStyle(
                                color: _inkSecondary,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: active > 0
                                      ? const Color(0xFFFFEDD5)
                                      : _bgSlate,
                                  borderRadius:
                                  BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$active',
                                  style: TextStyle(
                                    color: active > 0
                                        ? const Color(0xFFC2410C)
                                        : _inkSecondary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '$closed',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: _inkPrimary,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '\$${sales.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: sales > 0
                                    ? const Color(0xFF15803D)
                                    : _inkSecondary,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFF94A3B8),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _periodChip(String value, String label) {
    final bool selected = _selectedPeriod == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: true,
      checkmarkColor: Colors.white,
      selectedColor: _accentDark,
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? _accentDark : _borderSoft),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: TextStyle(
        color: selected ? Colors.white : _inkPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      onSelected: (_) {
        setState(() {
          _selectedPeriod = value;
          _customDate = null;
        });
        _fetchWaiterReports();
      },
    );
  }

  Widget _kpiCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderSoft),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _inkSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: _inkPrimary,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 1: WAITER CHALLENGES (HALF-WIDTH WAITER CARDS + CATEGORY PROGRESS BARS)
  // ===========================================================================
  Widget _buildChallengesView() {
    final List<String> waiterNames = _waiterReports.isNotEmpty
        ? _waiterReports
        .map((w) =>
        (w['display_name'] ?? w['waiter_name'] ?? '').toString())
        .where((n) => n.isNotEmpty)
        .toList()
        : _waiterChallengeProgress.keys.toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Waiter Challenges',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Track each waiter\'s daily item goals toward 100% completion',
                      style: TextStyle(fontSize: 13, color: _inkSecondary),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentDark,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _showCreateChallengeDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'New Challenge',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Empty State vs Active Challenges Grid
          if (_challenges.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderSoft),
              ),
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _bgSlate,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderSoft),
                    ),
                    child: const Icon(
                      Icons.emoji_events_outlined,
                      color: _inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No active challenges yet',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Click "+ New Challenge" to set a daily target for Food, Drink, or Dessert.',
                    style: TextStyle(fontSize: 13, color: _inkSecondary),
                  ),
                ],
              ),
            )
          else ...[
            // Active Challenge Pills Bar
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _challenges.map((ch) {
                final style = _categoryStyle(ch.categoryType);
                return Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderSoft),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: style.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(style.icon, size: 14, color: style.color),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        ch.itemName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: _inkPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '• ${ch.categoryType} (${ch.targetQty})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                          color: _inkSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () {
                          setState(() {
                            _challenges.removeWhere((c) => c.id == ch.id);
                          });
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: _inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),

            // Half-Width Waiter Cards (2-Column Grid)
            LayoutBuilder(
              builder: (context, constraints) {
                final double cardWidth = (constraints.maxWidth - 20) / 2;
                return Wrap(
                  spacing: 20,
                  runSpacing: 20,
                  children: waiterNames.map((waiterName) {
                    final progressMap =
                        _waiterChallengeProgress[waiterName] ?? {};
                    int completedCount = 0;
                    for (final ch in _challenges) {
                      final int sold = progressMap[ch.id] ?? 0;
                      if (sold >= ch.targetQty) completedCount++;
                    }

                    return SizedBox(
                      width: cardWidth > 340 ? cardWidth : constraints.maxWidth,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _borderSoft),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Waiter Header + Completed Badge
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: const Color(0xFFE0E7FF),
                                  child: Text(
                                    waiterName[0].toUpperCase(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    waiterName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: completedCount == _challenges.length
                                        ? const Color(0xFFDCFCE7)
                                        : _bgSlate,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: completedCount == _challenges.length
                                          ? const Color(0xFF86EFAC)
                                          : _borderSoft,
                                    ),
                                  ),
                                  child: Text(
                                    '$completedCount / ${_challenges.length} Done',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: completedCount == _challenges.length
                                          ? const Color(0xFF15803D)
                                          : _inkSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Divider(height: 1, color: _borderSoft),
                            const SizedBox(height: 14),

                            // Each Food / Drink / Dessert Bar inside the Waiter Card
                            ..._challenges.asMap().entries.map((entry) {
                              final int idx = entry.key;
                              final ch = entry.value;
                              final bool isLastBar =
                                  idx == _challenges.length - 1;
                              final int sold = progressMap[ch.id] ?? 0;
                              final double ratio =
                              (sold / ch.targetQty).clamp(0.0, 1.0);
                              final int pct = (ratio * 100).round();
                              final bool isComplete = pct >= 100;
                              final style = _categoryStyle(ch.categoryType);

                              return Padding(
                                padding:
                                EdgeInsets.only(bottom: isLastBar ? 0 : 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          style.icon,
                                          size: 16,
                                          color: style.color,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            ch.itemName,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: _inkPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '$sold/${ch.targetQty}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: _inkSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isComplete
                                                ? const Color(0xFFDCFCE7)
                                                : style.color
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                            BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '$pct%',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: isComplete
                                                  ? const Color(0xFF15803D)
                                                  : style.color,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _stepperButton(
                                          icon: Icons.remove_rounded,
                                          onTap: () => _adjustChallengeSold(
                                            waiterName,
                                            ch.id,
                                            -1,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        _stepperButton(
                                          icon: Icons.add_rounded,
                                          onTap: () => _adjustChallengeSold(
                                            waiterName,
                                            ch.id,
                                            1,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 7),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 8,
                                        backgroundColor: const Color(0xFFE2E8F0),
                                        valueColor:
                                        AlwaysStoppedAnimation<Color>(
                                          isComplete
                                              ? const Color(0xFF16A34A)
                                              : style.color,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepperButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _bgSlate,
          border: Border.all(color: _borderSoft),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 14, color: _inkPrimary),
      ),
    );
  }

  ({IconData icon, Color color}) _categoryStyle(String categoryType) {
    switch (categoryType) {
      case 'Drink':
        return (icon: Icons.local_bar_rounded, color: const Color(0xFF1D4ED8));
      case 'Dessert':
        return (icon: Icons.cake_outlined, color: const Color(0xFF7E22CE));
      default:
        return (icon: Icons.restaurant_rounded, color: const Color(0xFFC2410C));
    }
  }
}