import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nihao_kids/screens/parent_store_dialog.dart';
import 'package:nihao_kids/services/update_service.dart';
import 'package:nihao_kids/theme/app_theme.dart';
import 'package:nihao_kids/widgets/force_update_dialog.dart';
import 'package:nihao_kids/widgets/parental_gate_dialog.dart';

void main() {
  testWidgets('Update actions remain reachable on a compact screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: const Scaffold(
        body: ForceUpdateDialog(
          updateInfo: UpdateInfo(
            status: UpdateStatus.forceUpdateRequired,
            latestVersion: '1.0.12',
            latestBuildNumber: 13,
            title: 'Pembaruan NiHao Kids tersedia',
            message: 'Perbarui aplikasi untuk melanjutkan belajar bahasa Mandarin. '
                'Versi ini memperbaiki audio pelafalan dan mempertahankan progres belajar.',
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final update = find.widgetWithText(FilledButton, 'Perbarui aplikasi');
    final download = find.widgetWithText(TextButton, 'Unduh dari browser');
    await tester.ensureVisible(update);
    expect(update.hitTestable(), findsOneWidget);
    await tester.ensureVisible(download);
    expect(download.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Parent store fits a compact screen when purchases are unavailable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: Scaffold(body: ParentStoreDialog(onPurchaseCompleted: () {})),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Pembelian segera tersedia.'), findsOneWidget);
    expect(find.text('Rp49.000'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Rp49.000'), findsNothing);
    expect(find.text('Pulihkan pembelian'), findsNothing);
    final lastPack = find.text('Rp99.000');
    await tester.ensureVisible(lastPack);
    expect(lastPack.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('The parental gate remains usable with the keyboard open', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var unlocked = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(1.3),
          viewInsets: const EdgeInsets.only(bottom: 280),
        ),
        child: child!,
      ),
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => ParentalGateDialog.show(context, onPassed: () => unlocked = true),
          child: const Text('Open'),
        ),
      )),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final equation = find.textContaining(RegExp(r'\d+ \+ \d+ ='));
    await tester.ensureVisible(equation);
    expect(equation.hitTestable(), findsOneWidget);
    final terms = RegExp(r'\d+').allMatches(tester.widget<Text>(equation).data!);
    final answer = terms.map((match) => int.parse(match.group(0)!)).reduce((a, b) => a + b);
    final field = find.byType(TextField);
    await tester.ensureVisible(field);
    expect(field.hitTestable(), findsOneWidget);
    await tester.enterText(field, '$answer');
    await tester.tap(find.byType(ElevatedButton).hitTestable());
    await tester.pumpAndSettle();
    expect(unlocked, isTrue);
    expect(tester.takeException(), isNull);
  });
}
