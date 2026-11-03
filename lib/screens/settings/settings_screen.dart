import 'package:flutter/material.dart' hide Split;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/upi_parser.dart';
import '../../models/split.dart';
import '../split_popup/split_popup.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _bubbleEnabled = true;
  bool _autoSave = true;
  Map<String, bool> _perms = {};
  int _totalSplitsCount = 0;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final sms = await Permission.sms.status;
    final location = await Permission.location.status;
    final contacts = await Permission.contacts.status;
    final notification = await Permission.notification.status;
    final all = await AppDatabase.instance.getAllSplits();

    if (!mounted) return;
    setState(() {
      _bubbleEnabled = prefs.getBool('bubble_enabled') ?? true;
      _autoSave = prefs.getBool('auto_save') ?? true;
      _totalSplitsCount = all.length;
      _perms = {
        'SMS Detection': sms.isGranted,
        'Location Context': location.isGranted,
        'Contacts Access': contacts.isGranted,
        'Push Notifications': notification.isGranted,
      };
    });
  }

  Future<void> _saveToggle(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _simulatePayment() async {
    const sampleSms =
        'Dear SBI User, your A/C 9876 has been debited for Rs 580.00 on 03Nov26 by UPI to BLUE TOKAI COFFEE ref no 432109876543.';
    final payment = UpiParser.parse(sampleSms, 'SBIINB');

    if (payment != null) {
      final split = Split(
        amount: payment.amount,
        merchant: payment.merchant,
        bankName: payment.bankName,
        upiRef: payment.upiRef,
        isComplete: false,
        createdAt: payment.detectedAt,
      );
      final id = await AppDatabase.instance.insertSplit(split);
      await _loadAll();

      if (mounted) {
        SplitPopup.show(
          context,
          splitId: id,
          amount: payment.amount,
          merchant: payment.merchant,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B132B),
        leading: const BackButton(color: Colors.white),
        title: const Text(
          'Settings & Privacy',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Testing & Simulation ───────────────────────────────────────
          const _SectionHeader('DEVELOPER & TESTING'),
          _card(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('⚡', style: TextStyle(fontSize: 20)),
                ),
                title: const Text(
                  'Simulate UPI Payment',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                subtitle: const Text(
                  'Test auto-detection & popup instantly',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  onPressed: _simulatePayment,
                  child: const Text(
                    'Simulate',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ── Automation & Behaviour ─────────────────────────────────────
          const _SectionHeader('AUTOMATION PREFERENCES'),
          _card(
            children: [
              SwitchListTile(
                title: const Text(
                  'Show Floating Bubble',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                subtitle: const Text(
                  'Discreet green circle appears when payment is detected',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
                value: _bubbleEnabled,
                activeColor: const Color(0xFF059669),
                onChanged: (v) {
                  setState(() => _bubbleEnabled = v);
                  _saveToggle('bubble_enabled', v);
                },
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              SwitchListTile(
                title: const Text(
                  'Auto-Archive Unallocated Splits',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                subtitle: const Text(
                  'Saves with venue location & time after 3 minutes',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
                value: _autoSave,
                activeColor: const Color(0xFF059669),
                onChanged: (v) {
                  setState(() => _autoSave = v);
                  _saveToggle('auto_save', v);
                },
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ── Permissions ────────────────────────────────────────────────
          const _SectionHeader('DEVICE PERMISSIONS'),
          _card(
            children: _perms.entries.map((e) {
              return ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: e.value
                        ? const Color(0xFFD1FAE5)
                        : const Color(0xFFFEE2E2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    e.value ? Icons.check : Icons.close,
                    size: 16,
                    color: e.value
                        ? const Color(0xFF059669)
                        : const Color(0xFFEF4444),
                  ),
                ),
                title: Text(
                  e.key,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                trailing: e.value
                    ? const Text(
                        'Active',
                        style: TextStyle(
                          color: Color(0xFF059669),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      )
                    : TextButton(
                        onPressed: () async {
                          await openAppSettings();
                          await _loadAll();
                        },
                        child: const Text(
                          'Enable',
                          style: TextStyle(
                            color: Color(0xFFEF4444),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              );
            }).toList(),
          ),

          const SizedBox(height: 18),

          // ── Security & Integrity ───────────────────────────────────────
          const _SectionHeader('PRIVACY & STORAGE'),
          _card(
            children: [
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded,
                    color: Color(0xFF059669)),
                title: const Text(
                  '100% Offline Database',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  'Stored locally on your device ($_totalSplitsCount splits recorded)',
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              const ListTile(
                leading: Icon(Icons.verified_user_outlined,
                    color: Color(0xFF059669)),
                title: Text(
                  'No Cloud or Tracking',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  'Zero analytics, zero tracking, no bank credentials needed.',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
              ),
            ],
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Color(0xFF94A3B8),
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}
