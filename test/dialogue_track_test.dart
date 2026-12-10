import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nihao_kids/data/dialogue_track.dart';
import 'package:nihao_kids/screens/dialogue_track_screen.dart';
import 'package:nihao_kids/services/localization_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LessonBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      SynchronousFuture(File(key).readAsStringSync());

  @override
  Future<ByteData> load(String key) => throw UnsupportedError(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Grade 7 ships six complete units with offline Mandarin audio',
      () async {
    final track = await DialogueTrack.load('smp7');
    expect(track.units.length, 6);
    expect(track.units.map((unit) => unit.id).toSet().length, 6);
    for (final unit in track.units) {
      expect(unit.questionCount, 4);
      for (final (index, drill) in unit.drills.indexed) {
        expect(
            drill.meaningIndex, inInclusiveRange(0, drill.meanings.length - 1));
        expect(drill.replyIndex, inInclusiveRange(0, drill.replies.length - 1));
        for (final reply in [false, true]) {
          final asset =
              'assets/audio/words/${track.audioId(unit, index, reply: reply)}.mp3';
          expect(
              (await rootBundle.load(asset)).lengthInBytes, greaterThan(1000));
        }
      }
    }
  });

  testWidgets(
      'Listen, understand and reply persist the best score on a compact screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({'nh_dialogue_best_smp7_janji': 2});
    await LocalizationService().setLanguage(AppLanguage.id);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: DefaultAssetBundle(
        bundle: _LessonBundle(),
        child: const DialogueTrackScreen(trackId: 'smp7'),
      ),
    ));
    await tester.pumpAndSettle();

    Future<void> tap(String text) async {
      final target = find.text(text);
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, 100);
      } else {
        await tester.ensureVisible(target);
      }
      await tester.pumpAndSettle();
      expect(target.hitTestable(), findsOneWidget);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(find.text('1 dari 6 unit dilatih'), findsOneWidget);
    await tap('Janji sepulang sekolah');
    expect(find.text('我们几点见面？'), findsNothing);
    await tap('Tampilkan transkrip');
    expect(find.text('我们几点见面？'), findsOneWidget);
    await tap('Ke pertanyaan');
    await tap('Di mana kita bertemu?');
    await tester.scrollUntilVisible(find.text('Perhatikan jawabannya'), 80);
    expect(find.text('Perhatikan jawabannya'), findsOneWidget);
    await tap('Lanjut');
    await tap('我们四点见吧。');
    await tap('Lanjut');
    await tap('Ke pertanyaan');
    await tap('Kita bertemu di mana?');
    await tap('Lanjut');
    await tap('在校门口见吧。');
    await tap('Lihat hasil');
    expect(find.text('3 dari 4 jawaban benar'), findsOneWidget);
    expect(
        (await SharedPreferences.getInstance())
            .getInt('nh_dialogue_best_smp7_janji'),
        3);
    await tap('Kembali ke unit');
    await tester.scrollUntilVisible(find.text('1 dari 6 unit dilatih'), -100);
    expect(find.text('1 dari 6 unit dilatih'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
