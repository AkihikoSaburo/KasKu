// Simulasi keyboard muncul di setiap form dan dialog.
//
// Keyboard di HP mendorong `MediaQuery.viewInsets.bottom`, jadi ruang layar
// yang tersisa mengecil. Seperti di HP, halaman dibuka dulu dengan keyboard
// tertutup, lalu keyboard "dibuka" lewat `tester.view.viewInsets` saat setiap
// field diketuk satu per satu.
// Kalau ada RenderFlex yang overflow, Flutter melempar FlutterError dan
// `tester.takeException()` tidak lagi null, jadi test gagal.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasku/pages/budget_page.dart';
import 'package:kasku/pages/login_page.dart';
import 'package:kasku/pages/recurring_expense_form_page.dart';
import 'package:kasku/pages/recurring_expense_page.dart';
import 'package:kasku/pages/register_page.dart';
import 'package:kasku/pages/transaction_form_page.dart';
import 'package:kasku/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show buildApp;

/// Ukuran layar (logical pixel) + tinggi keyboard yang disimulasikan.
class _Screen {
  const _Screen(this.name, this.size, this.keyboard);
  final String name;
  final Size size;
  final double keyboard;
}

const _screens = [
  // HP Android kecil, keyboard ±300 dp.
  _Screen('potret 360x640', Size(360, 640), 300),
  // HP yang sama diputar: tinggi tinggal 360, keyboard ±200 dp.
  _Screen('lanskap 640x360', Size(640, 360), 200),
];

Future<void> _setScreen(WidgetTester tester, _Screen s) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = s.size;
  addTearDown(tester.view.reset);
}

Widget _wrap(Widget home) => buildApp(
  child: MaterialApp(theme: AppTheme.light(), home: home),
);

/// Untuk setiap field, ulangi alur di HP: keyboard tertutup → field diketuk
/// → keyboard muncul. Setelah keyboard muncul, pastikan tidak ada overflow.
///
/// Keyboard ditutup lagi sebelum field berikutnya, karena ListView membuang
/// field yang keluar layar saat ruang layar mengecil. Karena itu juga field
/// dikenali dari controller-nya, bukan dari urutannya: urutan berubah saat ada
/// yang dibuang, dan field di bawah baru dibuat setelah digulir.
Future<void> _tapEveryField(WidgetTester tester, _Screen s) async {
  final seen = <TextEditingController>{};
  while (true) {
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();

    final next = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller)
        .where((controller) => !seen.contains(controller))
        .firstOrNull;
    if (next == null) {
      // Belum tentu habis: field di bawah baru dibuat setelah digulir.
      final page = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      if (page.pixels >= page.maxScrollExtent) break;
      page.jumpTo((page.pixels + 200).clamp(0, page.maxScrollExtent));
      continue;
    }
    seen.add(next);

    final field = find.byWidgetPredicate(
      (w) => w is EditableText && w.controller == next,
    );
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(field, warnIfMissed: false);
    tester.view.viewInsets = FakeViewPadding(bottom: s.keyboard);
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'overflow saat keyboard muncul di field ke-${seen.length}',
    );
  }
  expect(seen, isNotEmpty, reason: 'tidak ada field di layar ini');
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  for (final s in _screens) {
    group('keyboard terbuka (${s.name})', () {
      testWidgets('Login', (tester) async {
        await _setScreen(tester, s);
        await tester.pumpWidget(_wrap(const LoginPage()));
        await tester.pumpAndSettle();
        await _tapEveryField(tester, s);
      });

      testWidgets('Daftar', (tester) async {
        await _setScreen(tester, s);
        await tester.pumpWidget(_wrap(const RegisterPage()));
        await tester.pumpAndSettle();
        await _tapEveryField(tester, s);
      });

      testWidgets('Tambah transaksi', (tester) async {
        await _setScreen(tester, s);
        await tester.pumpWidget(_wrap(const TransactionFormPage()));
        await tester.pumpAndSettle();
        await _tapEveryField(tester, s);
      });

      testWidgets('Form pengeluaran wajib', (tester) async {
        await _setScreen(tester, s);
        await tester.pumpWidget(_wrap(const RecurringExpenseFormPage()));
        await tester.pumpAndSettle();
        await _tapEveryField(tester, s);
      });

      testWidgets('Dialog atur anggaran', (tester) async {
        await _setScreen(tester, s);
        // Lewat aplikasi utuh: anggaran bulan ini dimuat saat app dibuka.
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Anggaran').last);
        await tester.pumpAndSettle();

        // Kartu Makan sudah punya anggaran, jadi dialognya paling penuh
        // (field batas + tombol Hapus, Batal, Simpan).
        // Scrollable pertama di dalam BudgetPage = ListView halaman.
        final makan = find.text('Makan');
        await tester.scrollUntilVisible(
          makan,
          100,
          scrollable: find
              .descendant(
                of: find.byType(BudgetPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(makan);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await _tapEveryField(tester, s);
      });

      testWidgets('Dialog bayar tagihan', (tester) async {
        await _setScreen(tester, s);
        await tester.pumpWidget(_wrap(const RecurringExpensePage()));
        await tester.pumpAndSettle();

        final bayar = find.widgetWithText(FilledButton, 'Bayar');
        await tester.ensureVisible(bayar.first);
        await tester.pumpAndSettle();
        await tester.tap(bayar.first);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await _tapEveryField(tester, s);
      });
    });
  }
}
