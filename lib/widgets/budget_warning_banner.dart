import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../state/budget_state.dart';

/// Banner merah yang muncul jika ada kategori melebihi anggaran.
/// Tidak menampilkan apa pun kalau semua aman.
class BudgetWarningBanner extends StatelessWidget {
  const BudgetWarningBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final over = context.watch<BudgetState>().overBudgetCategoryIds;
    if (over.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final names = over.map((id) => Category.byId(id).name).join(', ');
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Melebihi anggaran: $names',
                style: TextStyle(
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
