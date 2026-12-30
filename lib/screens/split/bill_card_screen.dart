import 'dart:ui' as ui;
import 'package:flutter/material.dart' hide Split;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_id.dart';
import '../../models/payment.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/splits_provider.dart';
import '../../widgets/common.dart';
import 'bill_card.dart';

/// Shows the card and sends it wherever the user likes, usually WhatsApp.
class BillCardScreen extends ConsumerStatefulWidget {
  final int splitId;
  const BillCardScreen({super.key, required this.splitId});

  @override
  ConsumerState<BillCardScreen> createState() => _BillCardScreenState();
}

class _BillCardScreenState extends ConsumerState<BillCardScreen> {
  final _card = GlobalKey();
  bool _sharing = false;

  Future<void> _share(String text) async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await SharePlus.instance.share(ShareParams(
        text: text,
        files: [
          XFile.fromData(png!.buffer.asUint8List(),
              mimeType: 'image/png', name: 'split.png'),
        ],
        fileNameOverrides: const ['split.png'],
      ));
    } catch (_) {
      if (mounted) toast(context, "Couldn't share the card. Try again.");
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final split = (ref.watch(splitsProvider).valueOrNull ?? const [])
        .where((s) => s.id == widget.splitId)
        .firstOrNull;
    final members = ref.watch(splitMembersProvider(widget.splitId));
    final settings = ref.watch(settingsProvider);
    if (split == null) return const Scaffold();
    final payments = [
      for (final p in ref.watch(paymentsProvider).valueOrNull ?? const <Payment>[])
        if (p.splitId == widget.splitId) p,
    ];
    final share = commonShare(members);
    final text = [
      '${split.merchant}: ${share != null ? '${money(share)} each' : money(split.amount)}.',
      if (settings.myVpa.isNotEmpty) 'Pay me on UPI: ${settings.myVpa}',
    ].join(' ');

    return Scaffold(
      appBar: AppBar(title: const Text('Send it')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  if (settings.myVpa.isEmpty) ...[
                    const _MyUpiForm(),
                    const SizedBox(height: 20),
                  ],
                  Center(
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _card,
                        child: BillCard(
                          split: split,
                          payments: payments,
                          members: members,
                          myName: settings.myName,
                          myVpa: settings.myVpa,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: dayColor(split.createdAt)),
                    onPressed: _sharing ? null : () => _share(text),
                    icon: const Icon(Icons.send),
                    label: const Text('Share to WhatsApp or anywhere'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asked once, the first time a card is made.
class _MyUpiForm extends ConsumerStatefulWidget {
  const _MyUpiForm();

  @override
  ConsumerState<_MyUpiForm> createState() => _MyUpiFormState();
}

class _MyUpiFormState extends ConsumerState<_MyUpiForm> {
  late final _name =
      TextEditingController(text: ref.read(settingsProvider).myName);
  final _vpa = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _vpa.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!isUpiId(_vpa.text)) {
      setState(() => _error = 'It looks like name@okaxis. Check it in your UPI app.');
      return;
    }
    final settings = ref.read(settingsProvider.notifier);
    await settings.setMyName(_name.text.trim());
    await settings.setMyVpa(_vpa.text.trim());
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line, width: 1.5),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add a QR so friends can pay you', style: display(20)),
            const SizedBox(height: 6),
            const Text('Saved on this phone. You only do this once.',
                style: TextStyle(color: AppColors.muted, fontSize: 15)),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Your name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _vpa,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                  hintText: 'Your UPI ID, like name@okaxis', errorText: _error),
            ),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: _save, child: const Text('Add QR')),
          ],
        ),
      );
}
