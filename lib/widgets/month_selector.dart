import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/transaction_state.dart';
import '../utils/format.dart';

/// "‹  Mei 2026  ›" — filter bulan yang dipakai bersama oleh Dashboard dan
/// daftar transaksi (state-nya ada di [TransactionState]).
class MonthSelector extends StatelessWidget {
  const MonthSelector({super.key});

  @override
  Widget build(BuildContext context) {
    // select: hanya rebuild jika bulan berubah, bukan setiap list berubah.
    final month = context.select<TransactionState, DateTime>(
        (s) => s.selectedMonthDate);

    return Row(
      children: [
        IconButton(
          tooltip: 'Bulan sebelumnya',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => context.read<TransactionState>().previousMonth(),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _pickMonth(context, month),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                formatMonth(month),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Bulan berikutnya',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => context.read<TransactionState>().nextMonth(),
        ),
      ],
    );
  }

  Future<void> _pickMonth(BuildContext context, DateTime current) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Pilih bulan',
    );
    if (picked == null || !context.mounted) return;
    await context.read<TransactionState>().loadMonth(picked.year, picked.month);
  }
}
