import 'package:material_ui/material_ui.dart';

import 'budget_page.dart';
import 'dashboard_page.dart';
import 'settings_page.dart';
import 'transaction_list_page.dart';

/// Kerangka utama dengan NavigationBar (M3) 4 tab.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  // Index tab adalah state LOKAL widget ini (tidak dipakai bersama),
  // jadi setState di sini sudah tepat.
  int _index = HomeTabs.beranda;

  static const _pages = <Widget>[
    DashboardPage(),
    TransactionListPage(),
    BudgetPage(),
    SettingsPage(),
  ];

  // Animasi pindah tab. Mulai dari 1 (selesai) supaya tab pertama langsung
  // tampil. Kalau animasi dimatikan di HP, Flutter mempersingkatnya sendiri.
  late final AnimationController _tabAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  late final CurvedAnimation _tabCurve =
      CurvedAnimation(parent: _tabAnim, curve: Curves.easeOutCubic);

  /// Arah geser: 1 = tab baru di kanan, -1 = di kiri.
  int _direction = 1;

  void _goTo(int index) {
    if (index == _index) return;
    setState(() {
      _direction = index > _index ? 1 : -1;
      _index = index;
    });
    _tabAnim.forward(from: 0);
  }

  @override
  void dispose() {
    _tabCurve.dispose();
    _tabAnim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HomeTabs(
      goTo: _goTo,
      child: Scaffold(
        // IndexedStack menjaga posisi scroll tiap tab saat berpindah.
        // Yang dianimasikan hanya pembungkusnya: tab baru memudar masuk
        // sambil bergeser sedikit.
        body: FadeTransition(
          opacity: _tabCurve,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0.06 * _direction, 0),
              end: Offset.zero,
            ).animate(_tabCurve),
            child: IndexedStack(index: _index, children: _pages),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _goTo,
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Beranda'),
            NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Transaksi'),
            NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet),
                label: 'Anggaran'),
            NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune),
                label: 'Pengaturan'),
          ],
        ),
      ),
    );
  }
}

/// Memberi halaman di dalam [HomeShell] cara pindah tab, misalnya tombol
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
