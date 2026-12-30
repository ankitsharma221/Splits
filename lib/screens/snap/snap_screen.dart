import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_story.dart';
import '../../models/payment.dart';
import '../../providers/days_provider.dart';
import '../../providers/payments_provider.dart';
import '../../widgets/common.dart';
import '../shell/app_shell.dart';
import 'snap_camera.dart';

/// Right after paying: one photo, or one tag, or just skip.
class SnapScreen extends ConsumerStatefulWidget {
  final Payment payment;
  const SnapScreen({super.key, required this.payment});

  @override
  ConsumerState<SnapScreen> createState() => _SnapScreenState();
}

class _SnapScreenState extends ConsumerState<SnapScreen> {
  late PaymentTag? _tag = usualTag(
      ref.read(paymentsProvider).valueOrNull ?? const [],
      widget.payment.payeeVpa);

  Future<void> _done([Uint8List? photo]) async {
    final notifier = ref.read(paymentsProvider.notifier);
    if (_tag != null) await notifier.setTag(widget.payment.id!, _tag);
    if (photo != null) await notifier.saveItemPhoto(widget.payment, photo);
    if (!mounted) return;
    ref.read(selectedDayProvider.notifier).state =
        dayOf(widget.payment.paidAt);
    ref.read(shellTabProvider.notifier).state = ShellTab.day;
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        value: lightBarIcons,
        child: Scaffold(
          backgroundColor: AppColors.ink,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 12, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('What did you get?',
                                style: display(28, color: Colors.white)),
                            const SizedBox(height: 4),
                            Text(
                              [
                                money(widget.payment.amount),
                                if (widget.payment.hasShop)
                                  widget.payment.shopName,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Color(0xFFC9C3D6), fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                            foregroundColor: Colors.white),
                        onPressed: _done,
                        child: Text(_tag == null ? 'Skip' : 'Done'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ref.watch(snapCameraProvider)(_done),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: TagPicker(
                    selected: _tag,
                    onDark: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onChanged: (t) => setState(() => _tag = t),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
