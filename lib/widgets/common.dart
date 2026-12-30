import 'package:flutter/material.dart' hide Split;
import '../core/photos/photo_store.dart';
import '../core/theme/app_theme.dart';
import '../models/day_note.dart';
import '../models/payment.dart';

/// A rounded pill the user can switch on or off.
class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  /// For use on photos and the camera.
  final bool onDark;

  const Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    final idle = onDark ? Colors.white.withValues(alpha: 0.16) : AppColors.mist;
    final ink = onDark && !selected ? Colors.white : AppColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? accent : idle,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 8)],
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "What was it?" answered with one tap.
class TagPicker extends StatelessWidget {
  final PaymentTag? selected;
  final ValueChanged<PaymentTag?> onChanged;
  final bool onDark;
  final EdgeInsets padding;

  const TagPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.onDark = false,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: Row(
          spacing: 8,
          children: [
            for (final tag in PaymentTag.values)
              Pill(
                label: tag.label,
                leading: Text(tag.emoji, style: const TextStyle(fontSize: 18)),
                selected: selected == tag,
                onDark: onDark,
                onTap: () => onChanged(selected == tag ? null : tag),
              ),
          ],
        ),
      );
}

/// A saved photo, cropped to fill its box. Shows a plain tile if the file has
/// gone missing.
class Photo extends StatelessWidget {
  final String photoKey;
  final double radius;
  final String? label;

  const Photo(this.photoKey, {super.key, this.radius = 20, this.label});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image(
          image: PhotoStore.image(photoKey),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          semanticLabel: label,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const ColoredBox(
            color: AppColors.mist,
            child: Center(
                child: Icon(Icons.image_not_supported_outlined,
                    color: AppColors.muted)),
          ),
        ),
      );
}

/// Shows [child] as a bottom sheet that moves up with the keyboard.
Future<T?> showSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // Always leaves a strip of the page to tap, so it's easy to close.
      constraints: BoxConstraints(
          maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * 0.92),
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(top: false, child: child),
      ),
    );

/// Shows [message] for a moment. Drawn above everything, because a snack bar
/// would be hidden behind an open sheet.
void toast(BuildContext context, String message) {
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) => _Toast(message, onDone: () => entry.remove()));
  Overlay.of(context, rootOverlay: true).insert(entry);
}

class _Toast extends StatefulWidget {
  final String message;
  final VoidCallback onDone;
  const _Toast(this.message, {required this.onDone});

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _time =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))
        ..forward().then((_) => widget.onDone());

  late final _opacity = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 5),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 88),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 7),
  ]).animate(_time);

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 104,
        child: IgnorePointer(
          child: FadeTransition(
            opacity: _opacity,
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Text(widget.message,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Asks before something that can't be undone.
Future<bool> confirmDelete(BuildContext context,
        {required String title, required String body, String action = 'Delete'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        title: Text(title, style: display(22)),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// A friend's initial in a coloured circle. The same person always gets the
/// same colour.
class Avatar extends StatelessWidget {
  final Person person;
  final double size;
  const Avatar(this.person, {super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final seed = person.key.codeUnits.fold(0, (a, b) => a + b);
    final name = person.name.trim();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dayColor(DateTime(2026, 6, 1 + seed % 7)),
      ),
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: display(size * 0.42)),
    );
  }
}

/// Big friendly message for a screen with nothing on it yet.
class EmptyNote extends StatelessWidget {
  final String emoji;
  final String title;
  final String body;
  final Widget? action;
  final bool onDark;
  const EmptyNote({
    super.key,
    required this.emoji,
    required this.title,
    required this.body,
    this.action,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 56)),
              const SizedBox(height: 16),
              Text(title,
                  style:
                      display(24, color: onDark ? Colors.white : AppColors.ink),
                  textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(body,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: onDark ? const Color(0xFFC9C3D6) : AppColors.muted,
                      fontSize: 16,
                      height: 1.45)),
              if (action != null) ...[const SizedBox(height: 24), action!],
            ],
          ),
        ),
      );
}
