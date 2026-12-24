import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/budget.dart';
import 'package:kasku/models/category.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/utils/format.dart';

void main() {
  final sample = TransactionModel(
    id: 'abc',
    amount: 10,
    currency: 'USD',
    amountIdr: 160000,
    categoryId: 'hiburan',
    type: TransactionType.expense,
    date: DateTime(2026, 5, 3, 10),
    note: 'Langganan',
    updatedAt: DateTime(2026, 5, 3, 11),
  );

  group('TransactionModel', () {
    test('toMap memakai int untuk DateTime dan String untuk enum', () {
      final map = sample.toMap();
      expect(map['date'], isA<int>());
      expect(map['updatedAt'], isA<int>());
      expect(map['type'], 'expense');
      expect(map['syncStatus'], 'draft');
    });

    test('fromMap(toMap()) sama dengan aslinya', () {
      expect(TransactionModel.fromMap(sample.toMap()), sample);
    });

    test('fromJson(toJson()) sama dengan aslinya', () {
      expect(TransactionModel.fromJson(sample.toJson()), sample);
    });

    test('create membuat UUID v4 yang unik', () {
      TransactionModel make() => TransactionModel.create(
            amount: 1,
            currency: 'IDR',
            amountIdr: 1,
            categoryId: 'makan',
            type: TransactionType.expense,
            date: DateTime(2026),
          );
      final a = make();
      final b = make();
      expect(a.id, isNot(b.id));
      expect(a.id.length, 36);
      expect(a.syncStatus, SyncStatus.draft);
    });

    test('copyWith mengganti field dan bisa mengosongkan note', () {
      final c = sample.copyWith(amount: 20, clearNote: true);
      expect(c.amount, 20);
      expect(c.note, isNull);
      expect(c.id, sample.id);
    });
  });

  test('Budget fromMap(toMap())', () {
    const b = Budget(id: 'b', categoryId: 'makan', year: 2026, month: 5, limit: 1e5);
    expect(Budget.fromMap(b.toMap()), b);
    expect(Budget.fromJson(b.toJson()), b);
  });

  test('Category fromMap(toMap()) dan fromJson(toJson())', () {
    const c = Category(
      id: 'c',
      name: 'Kopi',
      type: TransactionType.expense,
      iconCodePoint: 1,
      colorIndex: 3,
      archived: true,
    );
    expect(c.toMap()['archived'], 1); // SQLite tidak punya bool
    expect(Category.fromMap(c.toMap()), c);
    expect(Category.fromJson(c.toJson()), c);
  });

  test('Kategori default lengkap', () {
    expect(Category.ofType(TransactionType.expense).map((c) => c.name),
        ['Makan', 'Transport', 'Kos', 'Kuliah', 'Hiburan']);
    expect(Category.ofType(TransactionType.income).map((c) => c.name),
        ['Kiriman', 'Beasiswa', 'Gaji']);
  });

  test('parseAmount memahami format Indonesia', () {
    expect(parseAmount('1.500.000'), 1500000);
    expect(parseAmount('1.500,75'), 1500.75);
    expect(parseAmount('12.50'), 12.5);
    expect(parseAmount('15000'), 15000);
    expect(parseAmount(''), isNull);
    expect(parseAmount('abc'), isNull);
  });
}
