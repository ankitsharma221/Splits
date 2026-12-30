import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/services/reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_note.dart';
import '../../providers/days_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/people_picker.dart';

/// One line about the day, spoken or typed, and who was there.
Future<void> showRecapSheet(BuildContext context, DateTime day) =>
    showSheet(context, RecapSheet(day: day));

class RecapSheet extends ConsumerStatefulWidget {
  final DateTime day;
  const RecapSheet({super.key, required this.day});

  @override
  ConsumerState<RecapSheet> createState() => _RecapSheetState();
}

class _RecapSheetState extends ConsumerState<RecapSheet> {
  late final DayNote _old = ref.read(dayNoteProvider(widget.day));
  late final _text = TextEditingController(text: _old.note);
  late List<Person> _people = _old.people;
  final _speech = SpeechToText();
  bool _listening = false;
  bool _hindi = false;

  @override
  void dispose() {
    if (_listening) unawaited(_speech.cancel());
    _text.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final ready = await _speech.initialize(
      onStatus: (status) {
        if (mounted && (status == 'done' || status == 'notListening')) {
          setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    if (!ready) {
      toast(context, 'Voice is off on this phone. You can type instead.');
      return;
    }
    // Speaking again adds to what's already there.
    final before = _text.text.trim();
    setState(() => _listening = true);
    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        final said = result.recognizedWords;
        _text.text = before.isEmpty ? said : '$before $said';
        _text.selection = TextSelection.collapsed(offset: _text.text.length);
      },
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 4),
        listenFor: const Duration(seconds: 60),
        localeId: _hindi ? 'hi_IN' : 'en_IN',
      ),
    );
  }

  Future<void> _save() async {
    if (_listening) await _speech.stop();
    await ref.read(dayNotesProvider.notifier).save(DayNote(
        day: widget.day, note: _text.text.trim(), people: _people));
    // A second chance for anyone who said no during setup.
    if (ref.read(settingsProvider).reminderOn) {
      unawaited(ReminderService.instance.askPermission());
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('One line about this day', style: display(28)),
            const SizedBox(height: 6),
            const Text("Where you went, what happened. You'll thank yourself later.",
                style: TextStyle(color: AppColors.muted, fontSize: 16)),
            const SizedBox(height: 18),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 18, height: 1.35),
              decoration: const InputDecoration(
                  hintText: 'Sarojini by Rapido, momos, Aman was late'),
            ),
            if (!kIsWeb) ...[
              const SizedBox(height: 10),
              Row(
                spacing: 8,
                children: [
                  Pill(
                    label: _listening ? 'Listening…' : 'Speak',
                    leading:
                        Icon(_listening ? Icons.stop : Icons.mic, size: 20),
                    selected: _listening,
                    onTap: _toggleMic,
                  ),
                  if (!_listening)
                    Pill(
                      label: _hindi ? 'हिन्दी' : 'English',
                      leading: const Icon(Icons.translate, size: 18),
                      selected: false,
                      onTap: () => setState(() => _hindi = !_hindi),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            const Text('Who were you with?',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            PeoplePicker(
              suggestions: ref.watch(suggestedPeopleProvider(widget.day)),
              selected: _people,
              onChanged: (p) => setState(() => _people = p),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      );
}
