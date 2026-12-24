import 'package:material_ui/material_ui.dart';

/// Memberi halaman di dalam `HomeShell` cara pindah tab, misalnya tombol
/// ">" di kartu peringatan anggaran yang membuka tab Anggaran.
///
/// Murni navigasi UI (bukan state bisnis), jadi cukup InheritedWidget.
/// Di luar HomeShell (mis. halaman dibuka sendiri di test) hasilnya null.
class HomeTabs extends InheritedWidget {
  const HomeTabs({super.key, required this.goTo, required super.child});

  final ValueChanged<int> goTo;

  static const int beranda = 0;
  static const int transaksi = 1;
  static const int anggaran = 2;
  static const int pengaturan = 3;

  static HomeTabs? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<HomeTabs>();

  @override
  bool updateShouldNotify(HomeTabs oldWidget) => false;
}
