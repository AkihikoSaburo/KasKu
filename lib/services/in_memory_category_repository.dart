import '../models/category.dart';
import 'category_repository.dart';

/// Kategori di memori, untuk test.
class InMemoryCategoryRepository implements CategoryRepository {
  InMemoryCategoryRepository([List<Category>? initial])
    : _items = [...?initial];

  final List<Category> _items;

  @override
  Future<List<Category>> getAll() async => [..._items];

  @override
  Future<void> upsert(Category c) async {
    final i = _items.indexWhere((e) => e.id == c.id);
    if (i == -1) {
      _items.add(c);
    } else {
      _items[i] = c;
    }
  }
}
