import 'package:uuid/uuid.dart';

import '../models/budget.dart';
import 'budget_repository.dart';

/// Implementasi berbasis `List` (hilang saat app ditutup). Dipakai integration
/// test; aplikasi memakai `SqliteBudgetRepository`.
class InMemoryBudgetRepository implements BudgetRepository {
  InMemoryBudgetRepository([List<Budget>? initial]) : _items = [...?initial];

  /// Anggaran contoh untuk bulan berjalan. Anggaran "Hiburan" sengaja kecil
  /// supaya peringatan over-budget langsung terlihat.
  factory InMemoryBudgetRepository.withSampleData() {
    final now = DateTime.now();
    Budget b(String categoryId, double limit) => Budget(
          id: const Uuid().v4(),
          categoryId: categoryId,
          year: now.year,
          month: now.month,
          limit: limit,
        );
    return InMemoryBudgetRepository([
      b('makan', 600000),
      b('transport', 200000),
      b('hiburan', 100000),
    ]);
  }

  final List<Budget> _items;

  @override
  Future<List<Budget>> getByMonth(int year, int month) async {
    return _items.where((b) => b.year == year && b.month == month).toList();
  }

  @override
  Future<void> upsert(Budget b) async {
    final i = _items.indexWhere((e) => e.id == b.id);
    if (i == -1) {
      _items.add(b);
    } else {
      _items[i] = b;
    }
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((e) => e.id == id);
  }
}
