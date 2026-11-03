import 'dart:io';
import 'package:flutter/material.dart' hide Split;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/split.dart';
import '../../models/split_member.dart';
import '../../providers/splits_provider.dart';
import '../../core/database/app_database.dart';
import '../add_edit_split/add_edit_split_screen.dart';
import '../../widgets/info_row.dart';

class SplitDetailScreen extends ConsumerWidget {
  final int splitId;
  const SplitDetailScreen({super.key, required this.splitId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final splitAsync = ref.watch(splitsProvider).whenData(
      (splits) {
        final matches = splits.where((s) => s.id == splitId);
        return matches.isNotEmpty ? matches.first : null;
      },
    );
    final membersAsync = ref.watch(splitMembersProvider(splitId));

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B132B),
        leading: const BackButton(color: Colors.white),
        title: const Text(
          'Split Overview',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Split',
            icon: const Icon(Icons.edit_outlined, color: Colors.white70),
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => AddEditSplitScreen(splitId: splitId),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Delete Split',
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white70),
            onPressed: () => _confirmDelete(context, ref),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: splitAsync.when(
        data: (split) {
          if (split == null) {
            return const Center(
              child: Text(
                'Split not found or deleted.',
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            );
          }
          return _Body(split: split, membersAsync: membersAsync, ref: ref);
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF059669)),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete Split',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: const Text(
          'Are you sure you want to delete this split? This will remove all associated members and context.',
          style: TextStyle(color: Color(0xFF475569), fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(splitsProvider.notifier).deleteSplit(splitId);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final Split split;
  final AsyncValue<List<SplitMember>> membersAsync;
  final WidgetRef ref;

  const _Body({
    required this.split,
    required this.membersAsync,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr =
        DateFormat('EEE, d MMM yyyy • h:mm a').format(split.createdAt);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Hero Amount Card ─────────────────────────────────────────────
          _AmountCard(split: split),
          const SizedBox(height: 16),

          // ── Payment Context Card ─────────────────────────────────────────
          _SectionCard(
            title: 'Payment Context',
            icon: Icons.info_outline_rounded,
            children: [
              InfoRow(icon: '🕐', label: 'Time', value: dateStr),
              if (split.locationName != null && split.locationName!.isNotEmpty)
                InfoRow(icon: '📍', label: 'Location', value: split.locationName!),
              if (split.wifiName != null && split.wifiName!.isNotEmpty)
                InfoRow(icon: '📶', label: 'Wi-Fi', value: split.wifiName!),
              if (split.bankName != null && split.bankName!.isNotEmpty)
                InfoRow(icon: '🏦', label: 'Bank', value: split.bankName!),
              if (split.upiRef != null && split.upiRef!.isNotEmpty)
                InfoRow(icon: '🔖', label: 'UPI Ref', value: split.upiRef!),
              if (split.note != null && split.note!.isNotEmpty)
                InfoRow(icon: '📝', label: 'Note', value: split.note!),
              if (split.category != null && split.category!.isNotEmpty)
                InfoRow(icon: '🏷️', label: 'Category', value: split.category!),
            ],
          ),

          // ── Attached Photo ───────────────────────────────────────────────
          if (split.photoPath != null && split.photoPath!.isNotEmpty) ...[
            const SizedBox(height: 16),
            _PhotoCard(photoPath: split.photoPath!),
          ],

          const SizedBox(height: 16),

          // ── Split Members Section ────────────────────────────────────────
          membersAsync.when(
            data: (members) => _PeopleCard(
              members: members,
              split: split,
              ref: ref,
            ),
            loading: () => const Center(
              child: CircularProgressIndicator(color: Color(0xFF059669)),
            ),
            error: (e, _) => Text('Error loading members: $e'),
          ),

          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

// ── Hero Amount Card ───────────────────────────────────────────────────────────

class _AmountCard extends StatelessWidget {
  final Split split;
  const _AmountCard({required this.split});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B132B), Color(0xFF1C2541)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B132B).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  split.merchant,
                  style: const TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!split.isComplete)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: const Text(
                    '⚠️ Incomplete',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFB45309),
                    ),
                  ),
                )
              else if (split.isSettled)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF10B981)),
                  ),
                  child: const Text(
                    '✅ All Settled',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF047857),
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
              const Text(
                '₹',
                style: TextStyle(
                  color: Color(0xFFD4AF37),
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                split.amount.toStringAsFixed(0),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Section Card Container ────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF059669)),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

// ── Photo Card ─────────────────────────────────────────────────────────────────

class _PhotoCard extends StatelessWidget {
  final String photoPath;
  const _PhotoCard({required this.photoPath});

  @override
  Widget build(BuildContext context) {
    final file = File(photoPath);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.photo_outlined, size: 18, color: Color(0xFF059669)),
              SizedBox(width: 8),
              Text(
                'Attached Receipt / Bill',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(
                backgroundColor: Colors.transparent,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: file.existsSync()
                      ? Image.file(file, fit: BoxFit.contain)
                      : Container(
                          padding: const EdgeInsets.all(20),
                          color: Colors.white,
                          child: const Text('Image file not found'),
                        ),
                ),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: file.existsSync()
                  ? Image.file(
                      file,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      height: 120,
                      color: const Color(0xFFF1F5F9),
                      child: const Center(
                        child: Text('📸 Photo saved on device'),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── People Card ────────────────────────────────────────────────────────────────

class _PeopleCard extends StatelessWidget {
  final List<SplitMember> members;
  final Split split;
  final WidgetRef ref;

  const _PeopleCard({
    required this.members,
    required this.split,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('👥', style: TextStyle(fontSize: 22)),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No people assigned',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    'Tap edit in top bar to allocate split members.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final allSettled = members.every((m) => m.isSettled);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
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
                  const Icon(Icons.people_outline_rounded,
                      size: 18, color: Color(0xFF059669)),
                  const SizedBox(width: 8),
                  Text(
                    'Split Breakdown (${members.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...members.map((m) => _MemberRow(member: m, split: split, ref: ref)),
          const SizedBox(height: 14),
          if (!allSettled)
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.done_all_rounded, color: Color(0xFF059669)),
                label: const Text(
                  'Mark All as Settled',
                  style: TextStyle(
                    color: Color(0xFF059669),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF059669), width: 1.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _markAllSettled(context),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _markAllSettled(BuildContext context) async {
    final db = AppDatabase.instance;
    for (final m in members) {
      await db.updateMember(m.copyWith(isSettled: true));
    }
    if (split.id != null) {
      await db.updateSplit(split.copyWith(isSettled: true));
    }
    await ref.read(splitsProvider.notifier).refresh();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ All members marked as settled!'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    }
  }
}

class _MemberRow extends StatelessWidget {
  final SplitMember member;
  final Split split;
  final WidgetRef ref;

  const _MemberRow({
    required this.member,
    required this.split,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: const Color(0xFF0B132B),
            child: Text(
              member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Color(0xFFD4AF37),
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  '₹${member.amountOwed.toStringAsFixed(0)} owed',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          // Settle Toggle Chip
          GestureDetector(
            onTap: () async {
              final newSettled = !member.isSettled;
              await AppDatabase.instance.updateMember(
                member.copyWith(isSettled: newSettled),
              );
              // Re-check all members for this split
              final allMembers = await AppDatabase.instance
                  .getMembersForSplit(member.splitId);
              final allSettled = allMembers.every((m) => m.isSettled);
              await AppDatabase.instance.updateSplit(
                split.copyWith(isSettled: allSettled),
              );
              await ref.read(splitsProvider.notifier).refresh();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: member.isSettled
                    ? const Color(0xFFD1FAE5)
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: member.isSettled
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF59E0B),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    member.isSettled
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 13,
                    color: member.isSettled
                        ? const Color(0xFF047857)
                        : const Color(0xFFB45309),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    member.isSettled ? 'Paid' : 'Unpaid',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: member.isSettled
                          ? const Color(0xFF047857)
                          : const Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!member.isSettled &&
              member.phone != null &&
              member.phone!.isNotEmpty) ...[
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Send WhatsApp Reminder',
              icon: const Text('📲', style: TextStyle(fontSize: 18)),
              onPressed: () => _sendWhatsApp(context, member),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _sendWhatsApp(BuildContext context, SplitMember member) async {
    final phone = member.phone!.replaceAll(RegExp(r'\D'), '');
    final number = phone.startsWith('91') ? phone : '91$phone';
    final msg = Uri.encodeComponent(
      'Hi ${member.name}, you owe ₹${member.amountOwed.toStringAsFixed(0)} for "${split.merchant}". Please settle via UPI when you get a moment! 😊',
    );
    final url = Uri.parse('https://wa.me/$number?text=$msg');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('WhatsApp not found on this device')),
        );
      }
    }
  }
}
