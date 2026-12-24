import 'package:material_ui/material_ui.dart';

import '../models/category.dart';

/// Ikon yang bisa dipilih untuk kategori buatan pengguna, plus labelnya untuk
/// pembaca layar. Semuanya ikon Material.
///
/// Ditulis sebagai konstanta, dan ini penting: membuat `IconData(codePoint)`
/// secara dinamis membuat build release gagal melakukan "icon tree shaking".
/// Jadi ikon dicari dari daftar konstanta berdasarkan codePoint. Jangan
/// menghapus isi daftar ini: kategori yang sudah memakainya kehilangan ikon.
const List<({IconData icon, String label})> kCategoryIconChoices = [
  // Makan & belanja
  (icon: Icons.shopping_bag, label: 'Belanja'),
  (icon: Icons.shopping_cart, label: 'Keranjang'),
  (icon: Icons.local_cafe, label: 'Kopi'),
  (icon: Icons.fastfood, label: 'Jajan'),
  (icon: Icons.icecream, label: 'Es krim'),
  (icon: Icons.egg, label: 'Bahan makanan'),
  (icon: Icons.restaurant, label: 'Makan'),
  (icon: Icons.checkroom, label: 'Pakaian'),
  // Transport & perjalanan
  (icon: Icons.two_wheeler, label: 'Motor'),
  (icon: Icons.directions_car, label: 'Mobil'),
  (icon: Icons.local_gas_station, label: 'Bensin'),
  (icon: Icons.local_parking, label: 'Parkir'),
  (icon: Icons.directions_bus, label: 'Bus'),
  (icon: Icons.flight, label: 'Pesawat'),
  (icon: Icons.luggage, label: 'Liburan'),
  // Rumah & tagihan
  (icon: Icons.home, label: 'Rumah'),
  (icon: Icons.bolt, label: 'Listrik'),
  (icon: Icons.water_drop, label: 'Air'),
  (icon: Icons.wifi, label: 'Internet'),
  (icon: Icons.phone_android, label: 'Pulsa'),
  (icon: Icons.local_laundry_service, label: 'Laundry'),
  (icon: Icons.build, label: 'Perbaikan'),
  (icon: Icons.receipt_long, label: 'Tagihan'),
  // Kuliah & kerja
  (icon: Icons.school, label: 'Kuliah'),
  (icon: Icons.menu_book, label: 'Buku'),
  (icon: Icons.print, label: 'Cetak'),
  (icon: Icons.laptop, label: 'Laptop'),
  (icon: Icons.work, label: 'Kerja'),
  (icon: Icons.groups, label: 'Organisasi'),
  // Kesehatan & perawatan
  (icon: Icons.medical_services, label: 'Kesehatan'),
  (icon: Icons.medication, label: 'Obat'),
  (icon: Icons.fitness_center, label: 'Olahraga'),
  (icon: Icons.content_cut, label: 'Potong rambut'),
  (icon: Icons.spa, label: 'Perawatan'),
  // Hiburan & sosial
  (icon: Icons.movie, label: 'Film'),
  (icon: Icons.sports_esports, label: 'Game'),
  (icon: Icons.music_note, label: 'Musik'),
  (icon: Icons.subscriptions, label: 'Langganan'),
  (icon: Icons.pets, label: 'Hewan peliharaan'),
  (icon: Icons.card_giftcard, label: 'Hadiah'),
  (icon: Icons.favorite, label: 'Pasangan'),
  (icon: Icons.volunteer_activism, label: 'Donasi'),
  (icon: Icons.family_restroom, label: 'Keluarga'),
  // Uang
  (icon: Icons.payments, label: 'Uang'),
  (icon: Icons.savings, label: 'Tabungan'),
  (icon: Icons.trending_up, label: 'Investasi'),
  (icon: Icons.storefront, label: 'Jualan'),
  (icon: Icons.workspace_premium, label: 'Penghargaan'),
];

IconData categoryIcon(Category category) {
  // Ikon "Lainnya" tidak ada di pilihan supaya tidak tertukar.
  if (category.iconCodePoint == Icons.more_horiz.codePoint) {
    return Icons.more_horiz;
  }
  for (final choice in kCategoryIconChoices) {
    if (choice.icon.codePoint == category.iconCodePoint) return choice.icon;
  }
  return Icons.category;
}
