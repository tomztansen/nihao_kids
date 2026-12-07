import 'package:flutter/material.dart';
import '../data/curriculum_data.dart';
import '../models/models.dart';
import '../services/admob_service.dart';
import '../services/audio_service.dart';
import '../services/localization_service.dart';
import '../services/reward_service.dart';
import '../theme/app_theme.dart';
import '../widgets/hanzi_stroke_widget.dart';
import '../widgets/kid_button.dart';
import '../widgets/language_switch_button.dart';
import '../widgets/panda_avatar.dart';
import 'quiz_screen.dart';

class FlashcardScreen extends StatefulWidget {
  final LessonTopic lesson;
  final String? nextLessonId;

  const FlashcardScreen({
    Key? key,
    required this.lesson,
    this.nextLessonId,
  }) : super(key: key);

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  int _currentIndex = 0;
  bool _showStrokeTab = false;

  VocabItem get _currentVocab => widget.lesson.vocabs[_currentIndex];

  @override
  void initState() {
    super.initState();
    // Otomatis bunyikan kata saat kartu pertama terbuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playPronunciation();
    });
  }

  void _nextCard() {
    if (_currentIndex < widget.lesson.vocabs.length - 1) {
      setState(() => _currentIndex++);
      _playPronunciation();
    }
  }

  void _prevCard() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _playPronunciation();
    }
  }

  void _playPronunciation() {
    AudioService().playHanziVoice(_currentVocab.id, _currentVocab.pinyin);
  }

  void _handleStartQuiz() {
    final reward = RewardService();
    final loc = LocalizationService();

    // Level 1 selalu 100% GRATIS tanpa biaya bambu untuk onboarding
    final isLevel1 = CurriculumData.firstLessonIds.contains(widget.lesson.id);

    if (reward.isPremium || isLevel1) {
      _navigateToQuiz();
      return;
    }

    // Level 2+: Cek apakah memiliki energi bambu (>= 1)
    if (reward.bamboo >= 1) {
      reward.spendBamboo(1);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: AppColors.secondaryGreen,
          content: Text(loc.t('stamina_used_toast')),
        ),
      );
      _navigateToQuiz();
      return;
    }

    // Jika Bambu 0: Buka dialog isi ulang stamina bambu dengan video berhadiah
    _showBambooRefillDialog();
  }

  void _navigateToQuiz() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QuizScreen(
          lesson: widget.lesson,
          nextLessonId: widget.nextLessonId,
        ),
      ),
    );
  }

  void _showBambooRefillDialog() {
    final loc = LocalizationService();
    final reward = RewardService();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => ValueListenableBuilder<AppLanguage>(
        valueListenable: loc.languageNotifier,
        builder: (context, lang, _) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            contentPadding: const EdgeInsets.all(24),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PandaAvatar(
                  size: 90,
                  mood: PandaMood.thinking,
                ),
                const SizedBox(height: 14),
                Text(
                  loc.t('stamina_empty_title'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.pandaBlack,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  loc.t('stamina_empty_desc'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.3),
                ),
                const SizedBox(height: 20),
                KidButton(
                  text: loc.t('watch_ad_refill_btn'),
                  color: AppColors.coralOrange,
                  onPressed: () {
                    Navigator.of(ctx).pop(); // Tutup dialog
                    AdMobService().showRewardedAd(
                      onUserEarnedReward: () async {
                        // Tambah saldo +5 bambu
                        await reward.addRewardFromAd(bambooReward: 5, starReward: 0);
                        // Gunakan 1 bambu untuk kuis ini
                        await reward.spendBamboo(1);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.secondaryGreen,
                            content: Text(
                              loc.isEnglish
                                  ? '🎉 +5 Bamboo refilled! -1 Bamboo used for Quiz.'
                                  : '🎉 +5 Bambu terisi! -1 Bambu digunakan untuk Kuis.',
                            ),
                          ),
                        );
                        // Langsung otomatis lanjut masuk kuis tanpa klik lagi!
                        _navigateToQuiz();
                      },
                      onAdUnavailable: (msg) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: Colors.orange.shade800,
                            content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    loc.t('later_btn'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = LocalizationService();

    return ValueListenableBuilder<AppLanguage>(
      valueListenable: loc.languageNotifier,
      builder: (context, _, __) {
        final vocab = _currentVocab;
        final total = widget.lesson.vocabs.length;
        final toneColor = AppColors.getToneColor(vocab.tone);

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.lesson.localizedTitle, maxLines: 2,
                overflow: TextOverflow.ellipsis),
            actions: const [
              LanguageSwitchButton(compact: true),
              SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: (_currentIndex + 1) / total,
                          minHeight: 4,
                          backgroundColor: AppColors.paperLine,
                          color: AppColors.secondaryGreen,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('${_currentIndex + 1}/$total',
                          style: const TextStyle(color: AppColors.mutedInk)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _tab(loc.t('vocab_card'), false)),
                      const SizedBox(width: 8),
                      Expanded(child: _tab(loc.isEnglish ? 'Strokes' : 'Goresan', true)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey((vocab.id, _showStrokeTab)),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.paperLine),
                        ),
                        child: Column(
                          children: [
                            if (_showStrokeTab) ...[
                              HanziStrokeWidget(key: ValueKey(vocab.id), vocab: vocab),
                            ] else ...[
                              ExcludeSemantics(child: Text(vocab.emoji,
                                  style: const TextStyle(fontSize: 28))),
                              Text(vocab.hanzi, locale: const Locale('zh', 'CN'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 48, height: 1.15,
                                  fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(vocab.pinyin, textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 22, color: toneColor,
                                  fontWeight: FontWeight.w600)),
                              const SizedBox(height: 4),
                              Text(vocab.meaning, textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 18)),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _playPronunciation,
                                icon: const Icon(Icons.volume_up_outlined, size: 20),
                                label: Text(loc.t('listen_audio')),
                              ),
                              if (vocab.exampleSentenceHanzi != null) ...[
                                const Divider(height: 24, color: AppColors.paperLine),
                                Text(vocab.exampleSentenceHanzi!,
                                  locale: const Locale('zh', 'CN'),
                                  textAlign: TextAlign.center),
                                const SizedBox(height: 4),
                                Text('${vocab.exampleSentencePinyin ?? ""} (${vocab.exampleSentence ?? ""})',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 13, color: AppColors.mutedInk)),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        tooltip: loc.t('previous'),
                        onPressed: _currentIndex > 0 ? _prevCard : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: KidButton(
                          text: loc.t(_currentIndex == total - 1 ? 'quiz' : 'next'),
                          onPressed: _currentIndex == total - 1
                              ? _handleStartQuiz : _nextCard,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tab(String label, bool stroke) {
    final selected = _showStrokeTab == stroke;
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: () => setState(() => _showStrokeTab = stroke),
        style: TextButton.styleFrom(
          backgroundColor: selected ? const Color(0xFFE4EEE5) : Colors.transparent,
          foregroundColor: selected ? AppColors.secondaryGreen : AppColors.mutedInk,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}
