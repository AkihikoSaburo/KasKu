import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/category.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/in_memory_category_repository.dart';
import 'package:kasku/state/category_state.dart';
import 'package:kasku/state/transaction_state.dart';
import 'package:kasku/utils/category_icons.dart';

import '../helpers/fake_transaction_repository.dart';

void main() {
  const expense = TransactionType.expense;
  late InMemoryCategoryRepository repo;
  late CategoryState state;

  setUp(() {
    repo = InMemoryCategoryRepository();
    state = CategoryState(repo);
  });

  Future<Category> create(String name, {TransactionType type = expense}) =>
      state.create(name: name, type: type, iconCodePoint: 1);

  test('id tidak dikenal → Lainnya', () {
    expect(state.byId('tidak-ada').id, 'lainnya');
    expect(state.byId('makan').name, 'Makan');
  });

  test('Lainnya tidak bisa dipilih, kecuali masih dipakai data lama', () {
    List<String> ids({bool Function(String)? keep}) =>
        state.ofType(expense, keep: keep).map((c) => c.id).toList();
    expect(ids(), isNot(contains('lainnya')));
    expect(ids(keep: (id) => id == 'lainnya'), contains('lainnya'));
  });

  test('kategori baru muncul setelah bawaan, hanya di jenisnya', () async {
    final kopi = await create('  Kopi ');
    expect(kopi.name, 'Kopi');
    expect(state.byId(kopi.id), kopi);
    expect(state.isCustom(kopi.id), isTrue);
    expect(state.ofType(expense).last, kopi);
    expect(state.ofType(TransactionType.income), isNot(contains(kopi)));
  });

  test('warna bergiliran', () async {
    final a = await create('A');
    final b = await create('B');
    expect(a.colorIndex, isNot(b.colorIndex));
  });

  test('nama kosong atau sudah dipakai ditolak', () async {
    final kopi = await create('Kopi');
    expect(state.validateName(' ', expense), isNotNull);
    expect(state.validateName('makan', expense), isNotNull);
    expect(state.validateName('KOPI', expense), isNotNull);
    expect(state.validateName('KOPI', expense, exceptId: kopi.id), isNull);
    expect(state.validateName('Kopi', TransactionType.income), isNull);
  });

  test('dihapus: tidak bisa dipilih, tetapi nama lama tetap terbaca', () async {
    final kopi = await create('Kopi');
    await state.archive(kopi);
    expect(state.ofType(expense).map((c) => c.id), isNot(contains(kopi.id)));
    expect(
      state.ofType(expense, keep: (id) => id == kopi.id).map((c) => c.id),
      contains(kopi.id),
    );
    expect(state.byId(kopi.id).name, 'Kopi');
    expect(state.validateName('Kopi', expense), isNull);
  });

  test('akun berganti: kategori dimuat ulang', () async {
    final tx = TransactionState(FakeTransactionRepository());
    state.bindTo(tx);
    await pumpEventQueue();
    await repo.upsert(
      const Category(
        id: 'dari-cloud',
        name: 'Kopi',
        type: expense,
        iconCodePoint: 1,
      ),
    );
    expect(state.byId('dari-cloud').id, 'lainnya');
    await tx.reloadAll();
    await pumpEventQueue();
    expect(state.byId('dari-cloud').name, 'Kopi');
    state.dispose();
    tx.dispose();
  });

  test('ikon: pilihan unik, dan semua kategori bawaan punya ikon', () {
    final points = kCategoryIconChoices.map((c) => c.icon.codePoint);
    expect(points.toSet(), hasLength(kCategoryIconChoices.length));
    for (final c in Category.defaults) {
      expect(categoryIcon(c).codePoint, c.iconCodePoint);
    }
  });
}
