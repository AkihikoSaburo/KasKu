import 'package:kasku/models/budget.dart';
import 'package:kasku/services/budget_repository.dart';

/// Fake in-memory untuk test. Data dummy: anggaran Mei 2026.
class FakeBudgetRepository implements BudgetRepository {
  FakeBudgetRepository([List<Budget>? initial])
      : items = [...(initial ?? sampleBudgets())];

  final List<Budget> items;

  static List<Budget> sampleBudgets() => const [
        Budget(id: 'b1', categoryId: 'makan', year: 2026, month: 5, limit: 500000),
        Budget(id: 'b2', categoryId: 'hiburan', year: 2026, month: 5, limit: 100000),
      ];

  @override
  Future<List<Budget>> getByMonth(int year, int month) async {
    return items.where((b) => b.year == year && b.month == month).toList();
  }

  @override
  Future<void> upsert(Budget b) async {
    final i = items.indexWhere((e) => e.id == b.id);
    if (i == -1) {
      items.add(b);
    } else {
      items[i] = b;
    }
  }

  @override
  Future<void> delete(String id) async {
    items.removeWhere((e) => e.id == id);
  }
}
