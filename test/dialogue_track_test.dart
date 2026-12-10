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

  for (final grade in [7, 8, 9]) {
    test('Grade $grade ships six complete units with offline Mandarin audio',
        () async {
      final track = await DialogueTrack.load('smp$grade');
      expect(track.units.length, 6);
      expect(track.units.map((unit) => unit.id).toSet().length, 6);
      expect(track.pinyinOnDemand, grade > 7);
      for (final unit in track.units) {
        expect(unit.questionCount, 4);
        expect(unit.drills.where((drill) => drill.reading).length,
            grade == 9 ? 1 : 0);
        for (final (index, drill) in unit.drills.indexed) {
          if (grade > 7) expect(drill.question, isNotNull);
          expect(drill.meaningIndex,
              inInclusiveRange(0, drill.meanings.length - 1));
          expect(
              drill.replyIndex, inInclusiveRange(0, drill.replies.length - 1));
          if (drill.reading) {
            final assembled = drill.replies[drill.replyIndex].hanzi;
            expect(drill.fragments.length, greaterThan(1));
            expect(drill.fragments.toSet().length, drill.fragments.length);
            final inOrder = [...drill.fragments]..sort(
                (a, b) => assembled.indexOf(a).compareTo(assembled.indexOf(b)));
            expect(inOrder.join(), assembled);
            expect(drill.fragments.join(), isNot(assembled));
          }
          for (final reply in [false, true]) {
            final asset =
                'assets/audio/words/${track.audioId(unit, index, reply: reply)}.mp3';
            expect((await rootBundle.load(asset)).lengthInBytes,
                greaterThan(1000));
          }
        }
      }
    });
  }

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

    Future<void> tap(String text) => _tap(tester, text);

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

  testWidgets('Grade 9 reads, orders phrases and saves a separate score',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({'nh_dialogue_best_smp7_janji': 3});
    await LocalizationService().setLanguage(AppLanguage.id);
    await tester.pumpWidget(MaterialApp(
      home: DefaultAssetBundle(
        bundle: _LessonBundle(),
        child: const DialogueTrackScreen(trackId: 'smp9'),
      ),
    ));
    await tester.pumpAndSettle();
    Future<void> tap(String text) => _tap(tester, text);
    await tap('Pengumuman sekolah');
    expect(find.text('Baca'), findsOneWidget);
    final drill = (await DialogueTrack.load('smp9', bundle: _LessonBundle()))
        .units
        .first
        .drills
        .first;
    expect(find.text(drill.prompt.hanzi), findsOneWidget);
    expect(find.text(drill.prompt.pinyin), findsNothing);
    await tap('Tampilkan pinyin');
    expect(find.text(drill.prompt.pinyin), findsOneWidget);
    await tap('Ke pertanyaan');
    await tap('Hari pertemuan');
    await tap('Lanjut');
    await tap('地点不变。');
    await tap('Hapus bagian terakhir');
    await tap('读书会');
    await tap('改到周四，');
    await tap('地点不变。');
    await tap('Periksa balasan');
    await tap('Lanjut');
    expect(find.text('Simak'), findsOneWidget);
    await tap('Ke pertanyaan');
    await tap('Pukul 09.30');
    await tap('Lanjut');
    await tap('我负责布置，所以九点半到。');
    await tap('Lihat hasil');
    expect(find.text('4 dari 4 jawaban benar'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('nh_dialogue_best_smp9_pengumuman'), 4);
    expect(prefs.getInt('nh_dialogue_best_smp7_janji'), 3);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _tap(WidgetTester tester, String text) async {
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
