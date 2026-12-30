import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/reminder_service.dart';
import '../../core/services/sms_backup.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_id.dart';
import '../../providers/days_provider.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/splits_provider.dart';
import '../../widgets/common.dart';
import 'privacy_screen.dart';

final smsSupportedProvider =
    FutureProvider<bool>((_) => SmsInbox.isSupported());

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  SettingsNotifier get _settings => ref.read(settingsProvider.notifier);

  Future<void> _edit(
    String title,
    String value,
    Future<void> Function(String) save, {
    String? hint,
    String? Function(String)? check,
  }) =>
      showSheet<void>(
          context,
          _EditSheet(
              title: title, value: value, hint: hint, check: check, save: save));

  Future<void> _setReminder(bool on) async {
    await _settings.setReminderOn(on);
    if (!on) return;
    final allowed = await ReminderService.instance.askPermission();
    if (!allowed && !kIsWeb && mounted) {
      toast(context, 'Turn on notifications for SplitSnap in phone settings.');
    }
  }

  Future<void> _setSms(bool on) async {
    if (on && !(await Permission.sms.request()).isGranted) {
      if (mounted) {
        toast(context, 'Allow SMS for SplitSnap in phone settings first.');
      }
      return;
    }
    await _settings.setSmsBackup(on);
    if (!on) return;
    final before = (await ref.read(paymentsProvider.future)).length;
    await ref.read(paymentsProvider.notifier).syncSms();
    final found = (await ref.read(paymentsProvider.future)).length - before;
    if (mounted) {
      toast(context, found == 0
          ? 'On. Nothing missing from the last 7 days.'
          : 'On. Added $found payment${found == 1 ? '' : 's'} from the last 7 days.');
    }
  }

  Future<void> _backUp() async {
    setState(() => _busy = true);
    try {
      final zip = await BackupService.create();
      final now = ref.read(nowProvider)();
      final name = 'splitsnap-${DateFormat('yyyy-MM-dd').format(now)}.zip';
      final result = await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(zip, mimeType: 'application/zip', name: name)],
        fileNameOverrides: [name],
      ));
      if (result.status != ShareResultStatus.dismissed) {
        await _settings.setLastBackup(now);
      }
    } catch (_) {
      if (mounted) toast(context, "Couldn't make the backup. Check free space.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final picked = await FilePicker.pickFiles(
        type: FileType.custom, allowedExtensions: ['zip'], withData: true);
    final Uint8List? bytes = picked?.files.firstOrNull?.bytes;
    if (bytes == null || !mounted) return;
    final sure = await confirmDelete(context,
        title: 'Replace everything?',
        body: 'The backup takes the place of all days, photos and splits on '
            'this phone.',
        action: 'Replace');
    if (!sure) return;
    setState(() => _busy = true);
    try {
      await BackupService.restore(bytes);
      ref
        ..invalidate(paymentsProvider)
        ..invalidate(dayNotesProvider)
        ..invalidate(splitsProvider);
      if (mounted) toast(context, 'Your days are back.');
    } on BackupException catch (e) {
      if (mounted) toast(context, e.message);
    } catch (_) {
      if (mounted) {
        toast(context, "Couldn't restore that file. Nothing was changed.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final smsSupported = ref.watch(smsSupportedProvider).valueOrNull ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              const _Section('Getting paid back'),
              _Row(
                icon: Icons.person_outline,
                title: 'Your name',
                value: s.myName.isEmpty ? 'Add' : s.myName,
                onTap: () => _edit('Your name', s.myName, _settings.setMyName,
                    hint: 'Shown on your bill cards'),
              ),
              _Row(
                icon: Icons.qr_code_2,
                title: 'Your UPI ID',
                value: s.myVpa.isEmpty ? 'Add' : s.myVpa,
                onTap: () => _edit('Your UPI ID', s.myVpa, _settings.setMyVpa,
                    hint: 'name@okaxis',
                    check: (v) => v.isEmpty || isUpiId(v)
                        ? null
                        : 'It looks like name@okaxis. Check it in your UPI app.'),
              ),
              const _Section('Paying'),
              _SwitchRow(
                icon: Icons.qr_code_scanner,
                title: 'Scan here to pay',
                body: "Sends the shop's QR on to your UPI app, so you scan "
                    "once. Turns itself off if the app doesn't open it.",
                value: s.sendQr,
                onChanged: _settings.setSendQr,
              ),
              const _Section('Remembering'),
              _SwitchRow(
                icon: Icons.nights_stay_outlined,
                title: 'Night reminder',
                body: 'One quiet nudge on days you paid for something.',
                value: s.reminderOn,
                onChanged: _setReminder,
              ),
              if (s.reminderOn)
                _Row(
                  icon: Icons.schedule,
                  title: 'Remind me at',
                  value: s.reminderTime.format(context),
                  onTap: () async {
                    final time = await showTimePicker(
                        context: context, initialTime: s.reminderTime);
                    if (time != null) await _settings.setReminderTime(time);
                  },
                ),
              if (smsSupported)
                _SwitchRow(
                  icon: Icons.sms_outlined,
                  title: 'SMS backup',
                  body: 'Adds payments you forgot, and fills in amounts, from '
                      'bank SMS. Read on this phone only.',
                  value: s.smsBackup,
                  onChanged: _setSms,
                ),
              const _Section('Your data'),
              _Row(
                icon: Icons.upload_outlined,
                title: 'Back up',
                value: s.lastBackup == null
                    ? 'Never'
                    : DateFormat('d MMM y').format(s.lastBackup!),
                onTap: _busy ? null : _backUp,
              ),
              _Row(
                icon: Icons.download_outlined,
                title: 'Restore a backup',
                onTap: _busy ? null : _restore,
              ),
              _Row(
                icon: Icons.lock_outline,
                title: 'Privacy',
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const PrivacyScreen())),
              ),
              const SizedBox(height: 16),
              const Text(
                'Everything lives on this phone. If you lose it without a '
                'backup, your days are gone.',
                style: TextStyle(
                    color: AppColors.muted, fontSize: 15, height: 1.4),
              ),
            ],
          ),
          if (_busy) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  const _Section(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 4),
        child: Text(title, style: display(20)),
      );
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;
  const _Row({required this.icon, required this.title, this.value, this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        leading: Icon(icon, color: AppColors.ink),
        title: Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Text(value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.muted, fontSize: 15)),
              ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      );
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: value,
        onChanged: onChanged,
        secondary: Icon(icon, color: AppColors.ink),
        title: Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        subtitle: Text(body,
            style: const TextStyle(color: AppColors.muted, fontSize: 14)),
      );
}

class _EditSheet extends StatefulWidget {
  final String title;
  final String value;
  final String? hint;
  final String? Function(String)? check;
  final Future<void> Function(String) save;
  const _EditSheet({
    required this.title,
    required this.value,
    required this.save,
    this.hint,
    this.check,
  });

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _text = TextEditingController(text: widget.value);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _text.text.trim();
    final error = widget.check?.call(value);
    if (error != null) return setState(() => _error = error);
    await widget.save(value);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: display(26)),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              autofocus: true,
              autocorrect: false,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                  hintText: widget.hint, errorText: _error, errorMaxLines: 2),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      );
}
