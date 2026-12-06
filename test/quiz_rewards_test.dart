import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nihao_kids/data/curriculum_data.dart';
import 'package:nihao_kids/models/models.dart';
import 'package:nihao_kids/screens/lesson_map_screen.dart';
import 'package:nihao_kids/screens/quiz_screen.dart';
import 'package:nihao_kids/services/admob_service.dart';
import 'package:nihao_kids/services/localization_service.dart';
import 'package:nihao_kids/services/reward_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final loc = LocalizationService();
final rewards = RewardService();

Future<void> enterQuiz(WidgetTester tester, GradeLevel grade, LessonTopic lesson) async {
  await tester.binding.setSurfaceSize(const Size(480, 980));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(home: LessonMapScreen(gradeLevel: grade)));
  await tester.tap(find.text(lesson.localizedTitle).first);
  await tester.pumpAndSettle();
  for (int i = 1; i < lesson.vocabs.length; i++) {
    await tester.tap(find.text(loc.t('next')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(loc.t('quiz')));
  await tester.pumpAndSettle();
  expect(find.byType(QuizScreen), findsOneWidget);
}

Future<void> finishQuiz(WidgetTester tester, LessonTopic lesson) async {
  for (final _ in lesson.vocabs) {
    final target = lesson.vocabs.singleWhere((v) => find.text(v.hanzi).evaluate().isNotEmpty);
    await tester.tap(find.text(target.meaning));
    await tester.pumpAndSettle();
    final next = find.text(loc.t('quiz_next'));
    await tester.tap(next.evaluate().isNotEmpty ? next : find.text(loc.t('quiz_see_results')));
    await tester.pumpAndSettle();
  }
  expect(find.byType(AlertDialog), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'nh_lesson_stars_map_v1': '{}'});
    await rewards.initialize();
    await loc.setLanguage(AppLanguage.id);
    messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers'),
        (call) async {
      if (call.method == 'create') {
        final id = call.arguments['playerId'];
        messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'), (_) async => null);
      }
      if (call.method == 'stop') throw PlatformException(code: 'test-audio-unavailable');
      return null;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers.global'),
        (_) async => null);
    messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers.global/events'),
        (_) async => null);
  });

  for (final grade in CurriculumData.gradeLevels) {
    testWidgets('First quiz for ${grade.grade.name} is free with zero bamboo', (tester) async {
      final lessons = CurriculumData.getLessonsForGrade(grade.grade);
      await enterQuiz(tester, grade, lessons.first);
      expect(rewards.bamboo, 0);
      await finishQuiz(tester, lessons.first);
      expect(rewards.bamboo, 5);
      expect(rewards.isLessonUnlocked(lessons[1].id), isTrue);
      await tester.tap(find.text(loc.t('quiz_back_to_map')));
      await tester.pumpAndSettle();
      expect(find.byType(LessonMapScreen), findsOneWidget);
      await rewards.saveLessonProgress(lessonId: lessons.first.id, starsEarned: 3);
      expect(rewards.bamboo, 5);
    });
  }

  test('Existing progress survives the change of first lesson IDs', () async {
    SharedPreferences.setMockInitialValues({
      'nh_unlocked_levels': <String>['xx_num1', 'xx_tk_num', 'sd_greetings', 'sd_upper_intro', 'xx_pets'],
      'nh_bamboo_val': 12, 'nh_stars_val': 4, 'nh_xp_val': 60,
      'nh_lesson_stars_map_v1': '{"xx_pets":2}', 'nh_sec_sig_v2': 'eb603b664dc2cbd',
    });
    await rewards.initialize();
    await rewards.initialize();
    expect(rewards.unlockedLessons, containsAll(CurriculumData.firstLessonIds));
    expect(rewards.isLessonUnlocked('xx_pets'), isTrue);
    expect(rewards.getLessonStars('xx_pets'), 2);
    expect([rewards.bamboo, rewards.stars, rewards.xp], [12, 4, 60]);
  });

  testWidgets('Optional video credits two stars only on completion and returns to map',
      (tester) async {
    const sdk = 'com.rebeloid.unity_ads';
    const placement = AdMobService.unityRewardedPlacementId;
    const video = '$sdk/videoAd_$placement';
    var videosShown = 0;
    messenger.setMockMethodCallHandler(const MethodChannel(sdk), (call) async {
      if (call.method == 'showVideo') videosShown++;
      return null;
    });
    Future<void> event(String channel, String name) async {
      await messenger.handlePlatformMessage(channel, const StandardMethodCodec()
          .encodeMethodCall(MethodCall(name, {'placementId': placement})), (_) {});
      await tester.pumpAndSettle();
    }

    final grade = CurriculumData.gradeLevels.first;
    final lessons = CurriculumData.getLessonsForGrade(grade.grade);
    await rewards.saveLessonProgress(lessonId: lessons.first.id, starsEarned: 3, nextLessonId: lessons[1].id);
    await enterQuiz(tester, grade, lessons[1]);
    expect(rewards.bamboo, 4);
    // Let the bamboo-use message clear before tapping the bottom quiz button.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await finishQuiz(tester, lessons[1]);
    final before = rewards.stars;
    final bonus = find.text(loc.t('quiz_bonus_stars_btn'));
    await tester.tap(bonus);
    await tester.pumpAndSettle();
    expect(rewards.stars, before);
    await AdMobService().initialize();
    await event(sdk, 'initComplete');
    await event(video, 'loadComplete');
    await tester.tap(bonus);
    await event(video, 'showSkipped');
    expect(rewards.stars, before);
    await event(video, 'loadComplete');
    await tester.tap(bonus);
    await event(video, 'showComplete');
    await event(video, 'showComplete');
    await tester.tap(bonus);
    await tester.pumpAndSettle();
    await rewards.initialize();
    expect(rewards.stars, before + 2);
    await tester.tap(find.text(loc.t('quiz_back_to_map')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(LessonMapScreen), findsOneWidget);
    expect(videosShown, 2);
  });
}
