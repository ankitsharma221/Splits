import 'dart:io';
import 'package:flutter/material.dart' hide Split;
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/split.dart';
import '../../models/split_member.dart';
import '../../providers/splits_provider.dart';
import '../../core/database/app_database.dart';

class AddEditSplitScreen extends ConsumerStatefulWidget {
  final int? splitId; // null = new manual split
  const AddEditSplitScreen({super.key, this.splitId});

  @override
  ConsumerState<AddEditSplitScreen> createState() => _AddEditSplitScreenState();
}

class _AddEditSplitScreenState extends ConsumerState<AddEditSplitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _merchantCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String _category = 'Food';
  String _splitType = 'equal'; // 'equal' | 'custom'
  String? _photoPath;

  List<_MemberEntry> _members = [];
  bool _isLoading = false;

  Split? _existingSplit;

  static const _categories = [
    {'name': 'Food', 'emoji': '🍕'},
    {'name': 'Travel', 'emoji': '🚗'},
    {'name': 'Shopping', 'emoji': '🛍️'},
    {'name': 'Entertainment', 'emoji': '🎬'},
    {'name': 'Other', 'emoji': '💸'},
  ];

  @override
  void initState() {
    super.initState();
    if (widget.splitId != null) _loadExisting();
  }

  Future<void> _loadExisting() async {
    setState(() => _isLoading = true);
    final split = await AppDatabase.instance.getSplitById(widget.splitId!);
    final members =
        await AppDatabase.instance.getMembersForSplit(widget.splitId!);
    if (!mounted) return;
    setState(() {
      _existingSplit = split;
      if (split != null) {
        _merchantCtrl.text = split.merchant;
        _amountCtrl.text = split.amount.toStringAsFixed(0);
        _noteCtrl.text = split.note ?? '';
        _category = split.category ?? 'Food';
        _photoPath = split.photoPath;
      }
      _members = members
          .map((m) => _MemberEntry(
                name: m.name,
                phone: m.phone ?? '',
                amountCtrl:
                    TextEditingController(text: m.amountOwed.toStringAsFixed(0)),
              ))
          .toList();
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    for (final m in _members) {
      m.amountCtrl.dispose();
    }
    super.dispose();
  }

  void _recalculateEqual() {
    if (_splitType != 'equal' || _members.isEmpty) return;
    final total = double.tryParse(_amountCtrl.text) ?? 0;
    if (total <= 0) return;
    final share = total / _members.length;
    for (final m in _members) {
      m.amountCtrl.text = share.toStringAsFixed(0);
    }
  }

  double get _allocatedTotal {
    double sum = 0;
    for (final m in _members) {
      sum += double.tryParse(m.amountCtrl.text) ?? 0;
    }
    return sum;
  }

  Future<void> _pickContact() async {
    try {
      final granted = await FlutterContacts.requestPermission();
      if (!granted) return;
      final contact = await FlutterContacts.openExternalPick();
      if (contact == null) return;
      final phone =
          contact.phones.isNotEmpty ? contact.phones.first.number : '';
      setState(() {
        _members.add(_MemberEntry(
          name: contact.displayName.isNotEmpty
              ? contact.displayName
              : 'Friend',
          phone: phone,
          amountCtrl: TextEditingController(),
        ));
        _recalculateEqual();
      });
    } catch (_) {}
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked != null) setState(() => _photoPath = picked.path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountCtrl.text);
    final merchant = _merchantCtrl.text.trim();

    final split = (_existingSplit ??
            Split(
              amount: amount,
              merchant: merchant,
              note: _noteCtrl.text.trim(),
              category: _category,
              photoPath: _photoPath,
              isComplete: true,
              createdAt: DateTime.now(),
            ))
        .copyWith(
      amount: amount,
      merchant: merchant,
      note: _noteCtrl.text.trim(),
      category: _category,
      photoPath: _photoPath,
      isComplete: true,
    );

    int splitId;
    if (_existingSplit != null) {
      await ref.read(splitsProvider.notifier).updateSplit(split);
      splitId = _existingSplit!.id!;
      await AppDatabase.instance.deleteMembersForSplit(splitId);
    } else {
      splitId = await ref.read(splitsProvider.notifier).addSplit(split);
    }

    for (final m in _members) {
      final memberAmount = double.tryParse(m.amountCtrl.text) ?? 0;
      await AppDatabase.instance.insertMember(SplitMember(
        splitId: splitId,
        name: m.name,
        phone: m.phone.isNotEmpty ? m.phone : null,
        amountOwed: memberAmount,
      ));
    }

    await ref.read(splitsProvider.notifier).refresh();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0B132B),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFD4AF37)),
        ),
      );
    }

    final totalAmount = double.tryParse(_amountCtrl.text) ?? 0;
    final diff = totalAmount - _allocatedTotal;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B132B),
        leading: const BackButton(color: Colors.white),
        title: Text(
          widget.splitId != null ? 'Edit Expense' : 'Create Split',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              onPressed: _save,
              child: const Text(
                'Save',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Amount & Merchant Hero Card ────────────────────────────────
            _card(
              children: [
                const Text(
                  'AMOUNT PAID',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
                  decoration: const InputDecoration(
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFD4AF37),
                    ),
                    hintText: '0',
                    border: InputBorder.none,
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Enter payment amount';
                    final numVal = double.tryParse(v);
                    if (numVal == null || numVal <= 0) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                  onChanged: (_) => _recalculateEqual(),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _merchantCtrl,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Paid to (e.g. Swiggy, Tea Point, Rahul)',
                    border: InputBorder.none,
                    prefixIcon: Icon(Icons.storefront_outlined,
                        color: Color(0xFF059669)),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter payee/merchant' : null,
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ── Category Selector ──────────────────────────────────────────
            _card(
              children: [
                const Text(
                  'EXPENSE CATEGORY',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((c) {
                    final isSel = _category == c['name'];
                    return ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(c['emoji']!, style: const TextStyle(fontSize: 14)),
                          const SizedBox(width: 6),
                          Text(c['name']!),
                        ],
                      ),
                      selected: isSel,
                      selectedColor: const Color(0xFF0B132B),
                      backgroundColor: const Color(0xFFF1F5F9),
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : const Color(0xFF334155),
                        fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 13,
                      ),
                      showCheckmark: false,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: isSel
                              ? const Color(0xFF0B132B)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      onSelected: (_) =>
                          setState(() => _category = c['name']!),
                    );
                  }).toList(),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ── Note ───────────────────────────────────────────────────────
            _card(
              children: [
                TextFormField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: '📝 Add notes (e.g. Goa Trip Dinner, Airbnb...)',
                    border: InputBorder.none,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ── Receipt / Photo ────────────────────────────────────────────
            _card(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.receipt_long_rounded,
                        color: Color(0xFF059669)),
                  ),
                  title: const Text(
                    'Attach Receipt / Bill',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: Text(
                    _photoPath != null
                        ? 'Receipt attached ✓'
                        : 'Optional photo of bill/menu',
                    style: TextStyle(
                      color: _photoPath != null
                          ? const Color(0xFF059669)
                          : const Color(0xFF94A3B8),
                      fontSize: 12,
                    ),
                  ),
                  trailing: OutlinedButton(
                    onPressed: _pickPhoto,
                    child: Text(_photoPath != null ? 'Change' : 'Add'),
                  ),
                ),
                if (_photoPath != null) ...[
                  const SizedBox(height: 10),
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(_photoPath!),
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: GestureDetector(
                          onTap: () => setState(() => _photoPath = null),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close,
                                color: Colors.white, size: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),

            const SizedBox(height: 20),

            // ── People / Split Breakdown ───────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text(
                      '👥 Split with Friends',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (_members.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B132B),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${_members.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Equal'),
                      selected: _splitType == 'equal',
                      selectedColor: const Color(0xFF0B132B),
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: _splitType == 'equal'
                            ? Colors.white
                            : const Color(0xFF475569),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        _splitType = 'equal';
                        _recalculateEqual();
                      }),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('Custom'),
                      selected: _splitType == 'custom',
                      selectedColor: const Color(0xFF0B132B),
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: _splitType == 'custom'
                            ? Colors.white
                            : const Color(0xFF475569),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      showCheckmark: false,
                      onSelected: (_) =>
                          setState(() => _splitType = 'custom'),
                    ),
                  ],
                ),
              ],
            ),

            if (_splitType == 'custom' && totalAmount > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: diff == 0
                        ? const Color(0xFFD1FAE5)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: diff == 0
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF59E0B),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        diff == 0
                            ? '✅ Total balanced perfectly'
                            : (diff > 0
                                ? '⚠️ ₹${diff.toStringAsFixed(0)} unallocated'
                                : '⚠️ ₹${(-diff).toStringAsFixed(0)} over allocated'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: diff == 0
                              ? const Color(0xFF047857)
                              : const Color(0xFFB45309),
                        ),
                      ),
                      Text(
                        'Allocated: ₹${_allocatedTotal.toStringAsFixed(0)} / ₹${totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 8),

            ..._members.asMap().entries.map((entry) {
              final i = entry.key;
              final m = entry.value;
              return _MemberTile(
                entry: m,
                splitType: _splitType,
                onRemove: () => setState(() {
                  _members.removeAt(i);
                  _recalculateEqual();
                }),
              );
            }),

            const SizedBox(height: 8),

            // Add friend buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.contacts_outlined,
                        size: 18, color: Color(0xFF059669)),
                    label: const Text('Add Contact'),
                    onPressed: _pickContact,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.person_add_outlined,
                        size: 18, color: Color(0xFF059669)),
                    label: const Text('Type Name'),
                    onPressed: _addManualPerson,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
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
        children: children,
      ),
    );
  }

  void _addManualPerson() {
    showDialog(
      context: context,
      builder: (_) {
        final nameCtrl = TextEditingController();
        final phoneCtrl = TextEditingController();
        return AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            'Add Friend',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. Rahul, Priya',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                decoration: InputDecoration(
                  labelText: 'Phone (optional for WhatsApp reminders)',
                  hintText: 'e.g. 9876543210',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel',
                  style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                if (nameCtrl.text.trim().isNotEmpty) {
                  setState(() {
                    _members.add(_MemberEntry(
                      name: nameCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      amountCtrl: TextEditingController(),
                    ));
                    _recalculateEqual();
                  });
                }
                Navigator.pop(context);
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }
}

// ── Member entry model ─────────────────────────────────────────────────────────

class _MemberEntry {
  final String name;
  final String phone;
  final TextEditingController amountCtrl;
  _MemberEntry({
    required this.name,
    required this.phone,
    required this.amountCtrl,
  });
}

// ── Member tile ────────────────────────────────────────────────────────────────

class _MemberTile extends StatelessWidget {
  final _MemberEntry entry;
  final String splitType;
  final VoidCallback onRemove;

  const _MemberTile({
    required this.entry,
    required this.splitType,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFF0B132B),
          child: Text(
            entry.name.isNotEmpty ? entry.name[0].toUpperCase() : '?',
            style: const TextStyle(
              color: Color(0xFFD4AF37),
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        title: Text(
          entry.name,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: Color(0xFF0F172A),
          ),
        ),
        subtitle: entry.phone.isNotEmpty
            ? Text(entry.phone,
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12))
            : null,
        trailing: SizedBox(
          width: 100,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text(
                '₹',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color(0xFFD4AF37),
                ),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: TextField(
                  controller: entry.amountCtrl,
                  keyboardType: TextInputType.number,
                  readOnly: splitType == 'equal',
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onRemove,
                icon: const Icon(Icons.remove_circle_outline,
                    size: 18, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
