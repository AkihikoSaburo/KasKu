import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/budget.dart';
import 'package:kasku/state/budget_state.dart';

import '../helpers/fake_budget_repository.dart';

/// Permintaan bulan April ditahan sampai test menyelesaikannya.
class _SlowAprilRepository extends FakeBudgetRepository {
  final april = Completer<List<Budget>>();

  @override
  Future<List<Budget>> getByMonth(int year, int month) =>
      month == 4 ? april.future : super.getByMonth(year, month);
}

void main() {
  test(
    'bulan lama yang gagal belakangan tidak mengosongkan bulan aktif',
    () async {
      final repo = _SlowAprilRepository();
      final state = BudgetState(repo);
      addTearDown(state.dispose);

      final april = state.loadMonth(2026, 4);
      await state.loadMonth(2026, 5);
      expect(state.budgets, hasLength(2));

      repo.april.completeError(Exception('gagal'));
      await april;

      expect(state.budgets, hasLength(2));
      expect(state.error, isNull);
    },
  );

  test('bulan aktif yang gagal dimuat tetap menampilkan error', () async {
    final repo = _SlowAprilRepository();
    final state = BudgetState(repo);
    addTearDown(state.dispose);

    final april = state.loadMonth(2026, 4);
    repo.april.completeError(Exception('gagal'));
    await april;

    expect(state.error, contains('Gagal memuat anggaran'));
    expect(state.isLoading, isFalse);
  });
}
