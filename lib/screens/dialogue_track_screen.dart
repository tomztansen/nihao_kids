import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/dialogue_track.dart';
import '../services/audio_service.dart';
import '../services/localization_service.dart';
import '../theme/app_theme.dart';
import '../widgets/language_switch_button.dart';

class DialogueTrackScreen extends StatefulWidget {
  final String trackId;

  const DialogueTrackScreen({super.key, required this.trackId});

  @override
  State<DialogueTrackScreen> createState() => _DialogueTrackScreenState();
}

class _DialogueTrackScreenState extends State<DialogueTrackScreen> {
  Future<(DialogueTrack, SharedPreferences)>? _source;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _source ??= _load();
  }

  Future<(DialogueTrack, SharedPreferences)> _load() async => (
        await DialogueTrack.load(widget.trackId,
            bundle: DefaultAssetBundle.of(context)),
        await SharedPreferences.getInstance(),
      );

  @override
  Widget build(BuildContext context) {
    final localization = LocalizationService();
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: localization.languageNotifier,
      builder: (context, _, __) {
        final en = localization.isEnglish;
        return Scaffold(
          appBar: AppBar(
              title: Text(en ? 'Learning paths' : 'Jenjang belajar'),
              actions: const [LanguageSwitchButton(compact: true)]),
          body: SafeArea(
            child: FutureBuilder<(DialogueTrack, SharedPreferences)>(
              future: _source,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: TextButton(
                    onPressed: () => setState(() => _source = _load()),
                    child: Text(en ? 'Reload units' : 'Muat ulang unit'),
                  ));
                }
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                final (track, prefs) = snapshot.data!;
                final practiced = track.units
                    .where((unit) => prefs.containsKey(track.scoreKey(unit)))
                    .length;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _PaperPanel(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _MandarinText(MandarinLine('会话', ''),
                                large: true),
                            const SizedBox(height: 12),
                            Text(track.title.inLanguage(en),
                                style:
                                    Theme.of(context).textTheme.headlineSmall),
                            const SizedBox(height: 8),
                            Text(
                                en
                                    ? '$practiced of ${track.units.length} units practiced'
                                    : '$practiced dari ${track.units.length} unit dilatih',
                                style:
                                    const TextStyle(color: AppColors.mutedInk)),
                            const SizedBox(height: 12),
                            LinearProgressIndicator(
                                value: practiced / track.units.length,
                                semanticsLabel: en
                                    ? 'Practice progress'
                                    : 'Progres latihan'),
                          ]),
                    ),
                    const SizedBox(height: 16),
                    for (final (index, unit) in track.units.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: AppColors.cardSurface,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(Radius.circular(12)),
                            side: BorderSide(color: AppColors.paperLine),
                          ),
                          child: ListTile(
                            shape: const RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.all(Radius.circular(12))),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            leading: Text('${index + 1}',
                                style: const TextStyle(
                                    color: AppColors.secondaryGreen)),
                            title: Text(unit.title.inLanguage(en)),
                            subtitle: Text(unit.goal.inLanguage(en)),
                            trailing: Icon(
                                prefs.containsKey(track.scoreKey(unit))
                                    ? Icons.check_circle_outline
                                    : Icons.chevron_right,
                                color: AppColors.secondaryGreen),
                            onTap: () async {
                              await Navigator.of(context)
                                  .push(MaterialPageRoute<void>(
                                builder: (_) => _DialoguePractice(
                                    track: track, unit: unit, prefs: prefs),
                              ));
                              if (mounted) setState(() {});
                            },
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

enum _Step { listen, understand, reply }

class _DialoguePractice extends StatefulWidget {
  final DialogueTrack track;
  final DialogueUnit unit;
  final SharedPreferences prefs;

  const _DialoguePractice(
      {required this.track, required this.unit, required this.prefs});

  @override
  State<_DialoguePractice> createState() => _DialoguePracticeState();
}

class _DialoguePracticeState extends State<_DialoguePractice> {
  var _drillIndex = 0;
  var _step = _Step.listen;
  int? _selection;
  var _score = 0;
  var _showTranscript = false;
  var _saving = false;
  var _saveFailed = false;
  var _finished = false;

  DialogueDrill get _drill => widget.unit.drills[_drillIndex];
  int get _correct =>
      _step == _Step.reply ? _drill.replyIndex : _drill.meaningIndex;
  bool get _lastStep =>
      _step == _Step.reply && _drillIndex == widget.unit.drills.length - 1;

  void _play({bool reply = false}) {
    AudioService().playHanziVoice(
        widget.track.audioId(widget.unit, _drillIndex, reply: reply));
  }

  void _answer(int index) {
    if (_selection != null) return;
    setState(() {
      _selection = index;
      if (index == _correct) _score++;
    });
  }

  Future<void> _advance() async {
    if (_lastStep) {
      setState(() {
        _saving = true;
        _saveFailed = false;
      });
      var saved = false;
      try {
        final key = widget.track.scoreKey(widget.unit);
        final previous = widget.prefs.getInt(key);
        saved = previous != null && previous >= _score ||
            await widget.prefs.setInt(key, _score);
      } catch (_) {
        // Keep the completed attempt available for a retry.
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = !saved;
        _finished = saved;
      });
      return;
    }
    setState(() {
      _selection = null;
      switch (_step) {
        case _Step.listen:
          _step = _Step.understand;
          break;
        case _Step.understand:
          _step = _Step.reply;
          break;
        case _Step.reply:
          _drillIndex++;
          _step = _Step.listen;
          _showTranscript = false;
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final localization = LocalizationService();
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: localization.languageNotifier,
      builder: (context, _, __) {
        final en = localization.isEnglish;
        final labels = en
            ? ['Listen', 'Understand', 'Reply']
            : ['Dengar', 'Pahami', 'Balas'];
        final title = widget.unit.title.inLanguage(en);
        return Scaffold(
          appBar: AppBar(
              title: Text(en ? 'Dialogue practice' : 'Latihan dialog'),
              actions: const [LanguageSwitchButton(compact: true)]),
          body: SafeArea(
            bottom: false,
            child: ListView(
              key: ValueKey((_drillIndex, _step, _finished)),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                if (_finished)
                  _PaperPanel(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(en ? 'Unit complete' : 'Unit selesai',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text(en
                            ? '$_score of ${widget.unit.questionCount} correct'
                            : '$_score dari ${widget.unit.questionCount} jawaban benar'),
                      ]))
                else ...[
                  Text(
                      en
                          ? 'Dialogue ${_drillIndex + 1} of ${widget.unit.drills.length}'
                          : 'Dialog ${_drillIndex + 1} dari ${widget.unit.drills.length}',
                      style: const TextStyle(color: AppColors.mutedInk)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final (index, label) in labels.indexed)
                      Semantics(
                          selected: index == _step.index,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: index == _step.index
                                  ? const Color(0xFFE4EEE5)
                                  : AppColors.cardSurface,
                              border: Border.all(color: AppColors.paperLine),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(label,
                                style: TextStyle(
                                    color: index == _step.index
                                        ? AppColors.secondaryGreen
                                        : AppColors.mutedInk)),
                          )),
                  ]),
                  const SizedBox(height: 16),
                  _PaperPanel(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(_drill.scene.inLanguage(en)),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _play,
                          icon: const Icon(Icons.volume_up_outlined, size: 20),
                          label: Text(en ? 'Play dialogue' : 'Putar dialog'),
                        ),
                        if (_showTranscript ||
                            _step == _Step.reply ||
                            _selection != null) ...[
                          const SizedBox(height: 12),
                          _MandarinText(_drill.prompt, large: true),
                        ] else
                          TextButton(
                            onPressed: () =>
                                setState(() => _showTranscript = true),
                            child: Text(
                                en ? 'Show transcript' : 'Tampilkan transkrip'),
                          ),
                      ])),
                  if (_step != _Step.listen) ...[
                    const SizedBox(height: 16),
                    Text(
                        _step == _Step.understand
                            ? (en
                                ? 'What did you hear?'
                                : 'Apa maksud kalimat tadi?')
                            : (en
                                ? 'Choose a reply in Mandarin'
                                : 'Pilih balasan dalam Mandarin'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    for (var index = 0;
                        index <
                            (_step == _Step.reply
                                ? _drill.replies.length
                                : _drill.meanings.length);
                        index++)
                      _option(index, en),
                    if (_selection != null) _feedback(en),
                  ],
                  if (_saveFailed)
                    Text(en
                        ? 'Progress could not be saved. Try again.'
                        : 'Progres belum tersimpan. Coba lagi.'),
                ],
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: _finished
                  ? () => Navigator.pop(context)
                  : !_saving && (_step == _Step.listen || _selection != null)
                      ? _advance
                      : null,
              child: Text(_finished
                  ? (en ? 'Back to units' : 'Kembali ke unit')
                  : _saving
                      ? (en ? 'Saving' : 'Menyimpan')
                      : _saveFailed
                          ? (en ? 'Retry' : 'Coba lagi')
                          : _lastStep
                              ? (en ? 'See results' : 'Lihat hasil')
                              : _step == _Step.listen
                                  ? (en ? 'To the question' : 'Ke pertanyaan')
                                  : (en ? 'Continue' : 'Lanjut')),
            ),
          ),
        );
      },
    );
  }

  Widget _option(int index, bool en) {
    final selected = _selection == index;
    final correct = _selection != null && index == _correct;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        child: OutlinedButton(
          onPressed: _selection == null ? () => _answer(index) : null,
          style: OutlinedButton.styleFrom(
            alignment: AlignmentDirectional.centerStart,
            minimumSize: const Size.fromHeight(48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            foregroundColor: AppColors.pandaBlack,
            disabledForegroundColor: AppColors.pandaBlack,
            backgroundColor: AppColors.cardSurface,
            disabledBackgroundColor:
                correct ? const Color(0xFFE4EEE5) : AppColors.cardSurface,
            side: BorderSide(
                color: correct
                    ? AppColors.secondaryGreen
                    : selected
                        ? AppColors.tone1
                        : AppColors.paperLine),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: _step == _Step.reply
              ? _MandarinText(_drill.replies[index])
              : Text(_drill.meanings[index].inLanguage(en)),
        ),
      ),
    );
  }

  Widget _feedback(bool en) {
    final right = _selection == _correct;
    return Semantics(
        liveRegion: true,
        child: _PaperPanel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                right
                    ? (en ? 'Correct' : 'Benar')
                    : (en ? 'Review the answer' : 'Perhatikan jawabannya'),
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: right ? AppColors.secondaryGreen : AppColors.tone1)),
            const SizedBox(height: 8),
            Text(_step == _Step.reply
                ? _drill.replyMeaning.inLanguage(en)
                : _drill.meanings[_correct].inLanguage(en)),
            const SizedBox(height: 8),
            Text(_drill.explanation.inLanguage(en)),
            if (_step == _Step.reply)
              TextButton.icon(
                  onPressed: () => _play(reply: true),
                  icon: const Icon(Icons.volume_up_outlined, size: 20),
                  label: Text(en ? 'Hear the reply' : 'Dengarkan balasan')),
          ]),
        ));
  }
}

class _MandarinText extends StatelessWidget {
  final MandarinLine line;
  final bool large;

  const _MandarinText(this.line, {this.large = false});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(line.hanzi,
              locale: const Locale('zh', 'CN'),
              style: TextStyle(
                fontSize: large ? 28 : 18,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: large ? AppColors.secondaryGreen : AppColors.pandaBlack,
              )),
          if (line.pinyin.isNotEmpty)
            Text(line.pinyin,
                style:
                    const TextStyle(fontSize: 14, color: AppColors.mutedInk)),
        ],
      );
}

class _PaperPanel extends StatelessWidget {
  final Widget child;

  const _PaperPanel({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.paperLine)),
        child: child,
      );
}
