import 'package:flutter/material.dart' hide Split;
import 'package:intl/intl.dart';
import '../models/split.dart';

class SplitCard extends StatelessWidget {
  final Split split;
  final VoidCallback onTap;

  const SplitCard({super.key, required this.split, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('d MMM • h:mm a').format(split.createdAt);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: split.isComplete ? const Color(0xFFE2E8F0) : const Color(0xFFFDE68A),
          width: split.isComplete ? 1 : 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                // Category Jewel Icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: _categoryGradient(split.category),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: _categoryShadow(split.category),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      _categoryEmoji(split.category),
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Info Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              split.merchant,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: Color(0xFF0F172A),
                                letterSpacing: -0.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!split.isComplete)
                            Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFF59E0B),
                                  width: 0.8,
                                ),
                              ),
                              child: const Text(
                                'DRAFT',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFB45309),
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF94A3B8)),
                          const SizedBox(width: 4),
                          Text(
                            date,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (split.locationName != null && split.locationName!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            const Text('•', style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12)),
                            const SizedBox(width: 8),
                            const Icon(Icons.location_on_outlined, size: 12, color: Color(0xFF059669)),
                            const SizedBox(width: 2),
                            Expanded(
                              child: Text(
                                split.locationName!,
                                style: const TextStyle(
                                  color: Color(0xFF059669),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (split.note != null && split.note!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '📝 ${split.note}',
                            style: const TextStyle(
                              color: Color(0xFF475569),
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                // Amount & Status Badge
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${split.amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: split.isSettled
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: split.isSettled
                              ? const Color(0xFF10B981)
                              : const Color(0xFFF59E0B),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            split.isSettled
                                ? Icons.check_circle_rounded
                                : Icons.schedule_rounded,
                            size: 11,
                            color: split.isSettled
                                ? const Color(0xFF047857)
                                : const Color(0xFFB45309),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            split.isSettled ? 'Settled' : 'Pending',
                            style: TextStyle(
                              fontSize: 11,
                              color: split.isSettled
                                  ? const Color(0xFF047857)
                                  : const Color(0xFFB45309),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _categoryEmoji(String? category) {
    switch (category) {
      case 'Food':
        return '🍕';
      case 'Travel':
        return '🚗';
      case 'Shopping':
        return '🛍️';
      case 'Entertainment':
        return '🎬';
      default:
        return '💸';
    }
  }

  LinearGradient _categoryGradient(String? category) {
    switch (category) {
      case 'Food':
        return const LinearGradient(
          colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'Travel':
        return const LinearGradient(
          colors: [Color(0xFFBAE6FD), Color(0xFF0284C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'Shopping':
        return const LinearGradient(
          colors: [Color(0xFFDDD6FE), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'Entertainment':
        return const LinearGradient(
          colors: [Color(0xFFFBCFE8), Color(0xFFDB2777)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      default:
        return const LinearGradient(
          colors: [Color(0xFFA7F3D0), Color(0xFF059669)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  Color _categoryShadow(String? category) {
    switch (category) {
      case 'Food':
        return const Color(0xFFF59E0B).withValues(alpha: 0.25);
      case 'Travel':
        return const Color(0xFF0284C7).withValues(alpha: 0.25);
      case 'Shopping':
        return const Color(0xFF7C3AED).withValues(alpha: 0.25);
      case 'Entertainment':
        return const Color(0xFFDB2777).withValues(alpha: 0.25);
      default:
        return const Color(0xFF059669).withValues(alpha: 0.25);
    }
  }
}
