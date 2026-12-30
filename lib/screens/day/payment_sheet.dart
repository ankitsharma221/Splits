import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_story.dart';
import '../../models/payment.dart';
import '../../providers/payments_provider.dart';
import '../../widgets/common.dart';

/// Edits [payment], or adds one by hand to [day] (today by default).
Future<void> showPaymentSheet(BuildContext context,
        {Payment? payment, DateTime? day}) =>
    showSheet(context, PaymentSheet(payment: payment, day: day));

class PaymentSheet extends ConsumerStatefulWidget {
  final Payment? payment;
  final DateTime? day;
  const PaymentSheet({super.key, this.payment, this.day});

  @override
  ConsumerState<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<PaymentSheet> {
  late final Payment? _old = widget.payment;
  late final _amount = TextEditingController(
      text: _old?.amount.toStringAsFixed(2).replaceFirst('.00', ''));
  late final _item = TextEditingController(text: _old?.item);
  late final _shop = TextEditingController(
      text: _old?.payeeVpa != null ? _old?.nickname : _old?.payeeName);
  late final _place = TextEditingController(text: _old?.locationName);
  late PaymentTag? _tag = _old?.tag;
  late DateTime _paidAt = _old?.paidAt ?? _defaultTime();
  Uint8List? _photo;
  bool _saving = false;

  DateTime _defaultTime() {
    final now = ref.read(nowProvider)();
    final day = widget.day ?? now;
    return DateTime(day.year, day.month, day.day, now.hour, now.minute);
  }

  double get _value => double.tryParse(_amount.text) ?? 0;

  @override
  void dispose() {
    _amount.dispose();
    _item.dispose();
    _shop.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await ImagePicker()
          .pickImage(source: source, maxWidth: 1600, imageQuality: 80);
      final bytes = await file?.readAsBytes();
      if (bytes != null && mounted) setState(() => _photo = bytes);
    } on PlatformException {
      if (mounted) toast(context, "Couldn't open that. Check app permissions.");
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_paidAt));
    if (time == null) return;
    setState(() => _paidAt = DateTime(_paidAt.year, _paidAt.month, _paidAt.day,
        time.hour, time.minute));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final notifier = ref.read(paymentsProvider.notifier);
    final old = _old;
    var payment = old ??
        Payment(
          amount: _value,
          item: text(_item),
          tag: _tag,
          payeeName: text(_shop),
          locationName: text(_place),
          source: PaymentSource.manual,
          paidAt: _paidAt,
        );
    if (old == null) {
      payment = await notifier.addManual(payment);
    } else {
      await notifier.editDetails(
        old.id!,
        amount: _value,
        item: text(_item),
        tag: _tag,
        payeeName: old.payeeVpa != null ? old.payeeName : text(_shop),
        place: text(_place),
        paidAt: _paidAt,
      );
      if (old.payeeVpa != null && _shop.text.trim() != (old.nickname ?? '')) {
        await notifier.nameShop(old.payeeVpa!, _shop.text.trim());
      }
    }
    if (_photo != null) await notifier.saveItemPhoto(payment, _photo!);
    if (!mounted) return;
    Navigator.pop(context);
    if (old == null) {
      toast(context, 'Added to ${dayName(dayOf(_paidAt), now: ref.read(nowProvider)())}');
    }
  }

  Future<void> _delete() async {
    final sure = await confirmDelete(context,
        title: 'Delete this payment?',
        body: 'Its photo goes too. This only changes SplitSnap, not your bank.');
    if (!sure) return;
    await ref.read(paymentsProvider.notifier).remove(_old!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _photo != null || _old?.itemPhoto != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_old == null ? 'Add a payment' : 'What was this?',
              style: display(28)),
          const SizedBox(height: 16),
          if (hasPhoto || _old?.shopPhoto != null) ...[
            AspectRatio(
              aspectRatio: 4 / 3,
              child: _photo != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Image.memory(_photo!, fit: BoxFit.cover))
                  : Photo(_old!.photo!, radius: 24),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            spacing: 8,
            children: [
              Pill(
                label: hasPhoto ? 'Retake' : 'Take photo',
                leading: const Icon(Icons.photo_camera_outlined, size: 18),
                selected: false,
                onTap: () => _pickPhoto(ImageSource.camera),
              ),
              Pill(
                label: 'Gallery',
                leading: const Icon(Icons.photo_outlined, size: 18),
                selected: false,
                onTap: () => _pickPhoto(ImageSource.gallery),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _Field('Amount',
              controller: _amount,
              hint: '0',
              prefix: '₹ ',
              autofocus: _old == null,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              formatter: FilteringTextInputFormatter.allow(
                  RegExp(r'^\d{0,6}\.?\d{0,2}')),
              onChanged: (_) => setState(() {})),
          _Field('What did you buy?', controller: _item, hint: 'Momos'),
          TagPicker(
              selected: _tag, onChanged: (t) => setState(() => _tag = t)),
          const SizedBox(height: 16),
          _Field(
            _old?.payeeVpa != null
                ? 'What do you call this shop?'
                : 'Shop or person',
            controller: _shop,
            hint: _old?.payeeName ?? 'Momo stall',
            helper: _old?.payeeVpa != null
                ? 'SplitSnap will remember it next time you pay here.'
                : null,
          ),
          _Field('Place', controller: _place, hint: 'Sarojini Nagar'),
          OutlinedButton.icon(
            onPressed: _pickTime,
            icon: const Icon(Icons.schedule, size: 20),
            label: Text(clock(_paidAt)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _value > 0 && !_saving ? _save : null,
            child: const Text('Save'),
          ),
          if (_old != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: _delete,
              child: const Text('Delete payment'),
            ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final String? prefix;
  final String? helper;
  final bool autofocus;
  final TextInputType? keyboard;
  final TextInputFormatter? formatter;
  final ValueChanged<String>? onChanged;

  const _Field(
    this.label, {
    required this.controller,
    required this.hint,
    this.prefix,
    this.helper,
    this.autofocus = false,
    this.keyboard,
    this.formatter,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            TextField(
              controller: controller,
              autofocus: autofocus,
              keyboardType: keyboard,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [if (formatter != null) formatter!],
              onChanged: onChanged,
              style: const TextStyle(fontSize: 17),
              decoration: InputDecoration(
                  hintText: hint, prefixText: prefix, helperText: helper),
            ),
          ],
        ),
      );
}
