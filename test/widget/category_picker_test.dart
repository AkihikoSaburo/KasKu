import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/pages/transaction_form_page.dart';
import 'package:kasku/state/category_state.dart';
import 'package:kasku/state/transaction_state.dart';
import 'package:kasku/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_test.dart' show buildApp;

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Form dibuka dari halaman lain, supaya bisa ditutup setelah menyimpan.
  Future<BuildContext> openForm(WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TransactionFormPage(),
                ),
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Buka'));
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    return context;
  }

  Finder nameField() => find.widgetWithText(TextFormField, 'Mis. Kopi');

  testWidgets('buat kategori dari form, lalu simpan transaksi dengannya', (
    tester,
  ) async {
    final context = await openForm(tester);
    await tester.enterText(find.byType(TextField).first, '25000');
    await tester.pump();
    expect(find.text('25.000'), findsOneWidget);

    await tapVisible(tester, find.text('Buat baru'));
    await tapVisible(tester, find.text('Buat kategori'));
    expect(find.text('Nama wajib diisi'), findsOneWidget);

    await tester.enterText(nameField(), 'Kopi');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.bySemanticsLabel('Kopi').last);
    await tapVisible(tester, find.text('Buat kategori'));

    // Sheet tertutup dan kategori barunya langsung terpilih.
    expect(find.text('Kategori baru'), findsNothing);
    expect(find.text('Ubah Kopi'), findsOneWidget);

    await tester.tap(find.text('Simpan transaksi'));
    await tester.pumpAndSettle();
    if (!context.mounted) fail('halaman asal hilang');
    final categories = context.read<CategoryState>();
    final saved = context.read<TransactionState>().items;
    final custom = categories.ofType(saved.first.type).last;
    expect(custom.name, 'Kopi');
    expect(custom.iconCodePoint, Icons.local_cafe.codePoint);
    // Tanggal form = hari ini, sedangkan test menampilkan Mei 2026.
    final now = DateTime.now();
    await context.read<TransactionState>().loadMonth(now.year, now.month);
    if (!context.mounted) fail('halaman asal hilang');
    final t = context.read<TransactionState>().items.single;
    expect((t.amount, t.categoryId), (25000, custom.id));
    await tester.pumpAndSettle();
  });

  testWidgets('ubah nama lalu hapus kategori', (tester) async {
    await openForm(tester);
    await tapVisible(tester, find.text('Buat baru'));
    await tester.enterText(nameField(), 'Kopi');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Buat kategori'));

    await tapVisible(tester, find.text('Ubah Kopi'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Kopi'), 'Ngopi');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Simpan'));
    expect(find.text('Ubah Ngopi'), findsOneWidget);

    await tapVisible(tester, find.text('Ubah Ngopi'));
    await tapVisible(tester, find.text('Hapus'));
    await tapVisible(tester, find.text('Hapus').last);
    expect(find.text('Ngopi'), findsNothing);
    expect(find.text('Ubah Ngopi'), findsNothing);
  });

  testWidgets('nominal kosong tetap divalidasi walaupun tergulir jauh', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    final context = await openForm(tester);
    if (!context.mounted) fail('halaman asal hilang');
    // Beberapa kategori sendiri membuat form jauh lebih tinggi dari layar.
    for (var i = 0; i < 9; i++) {
      await context.read<CategoryState>().create(
        name: 'Kategori $i',
        type: TransactionType.expense,
        iconCodePoint: Icons.local_cafe.codePoint,
      );
    }
    await tester.pumpAndSettle();
    await tester.drag(find.text('Makan'), const Offset(0, -2000));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan transaksi'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Masukkan nominal'), findsOneWidget);
  });

  for (final (size, keyboard) in const [
    (Size(320, 568), 260.0),
    (Size(640, 360), 200.0),
  ]) {
    testWidgets('sheet tidak overflow saat keyboard terbuka ($size)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      await openForm(tester);
      await tapVisible(tester, find.text('Buat baru'));
      await tester.tap(nameField());
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tapVisible(tester, find.text('Buat kategori'));
      expect(find.text('Nama wajib diisi'), findsOneWidget);
    });
  }
}
