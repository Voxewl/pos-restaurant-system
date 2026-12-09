import 'package:flutter/material.dart';

class DishCard extends StatelessWidget {
  final dynamic item;
  final VoidCallback onTap;
  final VoidCallback? onNoteTap;

  const DishCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onNoteTap,
  });

  @override
  Widget build(BuildContext context) {
    final String name = (item['name'] ?? item['item_name'] ?? '').toString();
    final double price = double.tryParse((item['price'] ?? 0.0).toString()) ?? 0.0;
    final bool isAvailable = item['is_available'] ?? true;
    final int? maxServings = item['max_servings'] is num
        ? (item['max_servings'] as num).toInt()
        : int.tryParse(item['max_servings']?.toString() ?? '');
    final bool isLowPortions =
        isAvailable && maxServings != null && maxServings > 0 && maxServings <= 3;

    return Opacity(
      opacity: isAvailable ? 1.0 : 0.55,
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 8),
        color: isAvailable ? Colors.white : const Color(0xFFF1F5F9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: isAvailable ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: isAvailable
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF64748B),
                                decoration: isAvailable
                                    ? TextDecoration.none
                                    : TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                          if (!isAvailable) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                              child: const Text(
                                'SOLD OUT',
                                style: TextStyle(
                                  color: Color(0xFFB91C1C),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ] else if (isLowPortions) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0xFFFCD34D),
                                ),
                              ),
                              child: Text(
                                'Only $maxServings left',
                                style: const TextStyle(
                                  color: Color(0xFFB45309),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '\$${price.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isAvailable
                            ? const Color(0xFF15803D)
                            : const Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                GestureDetector(
                  onTap: isAvailable ? onNoteTap : null,
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_note,
                        size: 15,
                        color: isAvailable
                            ? const Color(0xFF1E40AF)
                            : const Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAvailable
                            ? 'Add description / special note'
                            : 'Unavailable — out of stock',
                        style: TextStyle(
                          color: isAvailable
                              ? const Color(0xFF1E40AF)
                              : const Color(0xFF94A3B8),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}