import 'package:flutter/material.dart';
import '../data/curriculum_data.dart';
import '../models/models.dart';
import '../services/admob_service.dart';
import '../services/audio_service.dart';
import '../services/localization_service.dart';
import '../services/reward_service.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import '../widgets/force_update_dialog.dart';
import '../widgets/language_switch_button.dart';
import '../widgets/panda_avatar.dart';
import 'dialogue_track_screen.dart';
import 'lesson_map_screen.dart';
import 'panda_shop_screen.dart';

class GradeSelectionScreen extends StatefulWidget {
  const GradeSelectionScreen({Key? key}) : super(key: key);

  @override
  State<GradeSelectionScreen> createState() => _GradeSelectionScreenState();
}

class _GradeSelectionScreenState extends State<GradeSelectionScreen> {
  int get _bambooCount => RewardService().bamboo;
  int get _starsCount => RewardService().stars;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAppUpdate();
    });
  }

  Future<void> _checkAppUpdate() async {
    final updateInfo = await UpdateService().checkForUpdate();
    if (!mounted) return;
    if (updateInfo.isForceUpdate) {
      ForceUpdateDialog.show(context, updateInfo);
    }
  }

  void _watchAdForBamboo() {
    final loc = LocalizationService();
    AdMobService().showRewardedAd(
      onUserEarnedReward: () async {
        await RewardService().addRewardFromAd(bambooReward: 5, starReward: 3);
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.secondaryGreen,
            content: Text(
              loc.t('ad_reward_success'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
      },
      onAdUnavailable: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.orange.shade800,
            content: Text(
              msg,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
      },
    );
  }

  void _playPandaGreeting() {
    AudioService().playHanziVoice('p39', 'nǐ hǎo');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 1),
        backgroundColor: AppColors.primaryYellow,
        content: Text(
          '🔊 Panda Bao Bao: "Ni Hao! (你好)"',
          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.pandaBlack),
        ),
      ),
    );
  }

  void _openPandaShop() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PandaShopScreen()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final loc = LocalizationService();

    return ValueListenableBuilder<AppLanguage>(
      valueListenable: loc.languageNotifier,
      builder: (context, _, __) {
        final english = loc.isEnglish;
        return Scaffold(
          appBar: AppBar(
            title: const Padding(
              padding: EdgeInsetsDirectional.only(start: 16),
              child: Text('NiHao Kids'),
            ),
            actions: const [
              LanguageSwitchButton(compact: true),
              SizedBox(width: 12),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('$_bambooCount ${english ? 'bamboo' : 'bambu'}'),
                    Text('$_starsCount ${english ? 'stars' : 'bintang'}'),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4EEE5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '你好',
                              locale: const Locale('zh', 'CN'),
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            Text(english ? 'Meet Bao Bao' : 'Kenalan dengan Bao Bao'),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: _playPandaGreeting,
                              icon: const Icon(Icons.volume_up_outlined, size: 20),
                              label: Text(english ? 'Listen' : 'Dengarkan'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const ExcludeSemantics(child: PandaAvatar(size: 72)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  loc.t('select_grade'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                for (final grade in CurriculumData.gradeLevels)
                  _buildGradeCard(grade),
                for (final grade in [7, 8, 9])
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: AppColors.cardSurface,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppColors.paperLine),
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.forum_outlined,
                          color: AppColors.secondaryGreen),
                      title:
                          Text(english ? 'Grade $grade' : 'SMP kelas $grade'),
                      subtitle: Text(switch (grade) {
                        8 => english
                            ? 'Reasons and comparisons · 6 units'
                            : 'Alasan dan perbandingan · 6 unit',
                        9 => english
                            ? 'Reading and short replies · 6 units'
                            : 'Bacaan dan balasan singkat · 6 unit',
                        _ => english
                            ? 'Everyday Mandarin · 6 units'
                            : 'Percakapan Mandarin · 6 unit',
                      }),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) =>
                            DialogueTrackScreen(trackId: 'smp$grade'),
                      )),
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                      onPressed: _watchAdForBamboo,
                      icon: const Icon(Icons.ondemand_video_outlined, size: 18),
                      label: Text(english ? 'Watch for bamboo' : 'Tonton untuk bambu'),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _openPandaShop,
                    icon: const Icon(Icons.checkroom_outlined, size: 20),
                    label: Text(loc.t('panda_shop')),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGradeCard(GradeLevel grade) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: AppColors.cardSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.paperLine),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LessonMapScreen(gradeLevel: grade),
            ),
          );
          if (mounted) setState(() {});
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: grade.secondaryColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ExcludeSemantics(child: Text(grade.icon,
                    style: const TextStyle(fontSize: 22))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(grade.localizedTitle, style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600,
                    )),
                    const SizedBox(height: 4),
                    Text(grade.localizedAgeRange, style: const TextStyle(
                      fontSize: 13, color: AppColors.mutedInk,
                    )),
                    Text(grade.localizedSubtitle, style: const TextStyle(
                      fontSize: 13, color: AppColors.mutedInk,
                    )),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: AppColors.mutedInk),
            ],
          ),
        ),
      ),
    );
  }
}
