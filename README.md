<div align="center">

<img src="docs/images/banner.webp" alt="KasKu: uang bulanan aman sampai akhir bulan" width="100%">

<br><br>

**Aplikasi Android pencatat keuangan untuk anak kos.**<br>
Catat transaksi, jaga anggaran, dan pantau tagihan bulanan, termasuk saat tidak ada internet.

![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth_·_Firestore_·_FCM-DD2C00?style=for-the-badge&logo=firebase&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-Offline--first-003B57?style=for-the-badge&logo=sqlite&logoColor=white)
[![Lisensi MIT](https://img.shields.io/badge/Lisensi-MIT-4F46E5?style=for-the-badge)](LICENSE)

[Fitur](#fitur) · [Tampilan](#tampilan) · [Menjalankan](#menjalankan-aplikasi) · [Pengujian](#pengujian) · [Arsitektur](#arsitektur) · [API](#endpoint-api) · [Struktur data](#struktur-data) · [Tim](#tim)

</div>

## Fitur

| | |
|---|---|
| 💰 **Ringkasan bulanan** | Saldo, pemasukan, pengeluaran, dan grafik donat per kategori, dengan filter per bulan |
| 🧾 **Pengeluaran wajib** | Tagihan rutin seperti kos, listrik, dan WiFi. Ada status lunas, segera jatuh tempo, dan terlambat. Menekan **Bayar** otomatis mencatat transaksinya |
| 🎯 **Anggaran per kategori** | Batas pengeluaran tiap bulan, dengan peringatan begitu batasnya terlewati |
| 💱 **8 mata uang** | IDR, USD, EUR, SGD, MYR, JPY, SAR, dan AUD, dikonversi ke rupiah dengan kurs terbaru |
| 🏷️ **Kategori sendiri** | Buat kategori baru dengan nama bebas dan pilihan 48 ikon |
| 📴 **Tetap jalan saat offline** | Transaksi disimpan di HP sebagai draf, lalu dikirim sendiri saat internet kembali |
| ☁️ **Data ikut akun** | Pasang ulang aplikasi atau ganti HP, lalu masuk lagi: datanya dipulihkan dari cloud |
| 📡 **Status cloud realtime** | Kartu di Pengaturan membaca Firestore secara langsung, jadi jumlah transaksi yang tersimpan di cloud selalu terbaru |
| 🔐 **Masuk dengan email atau Google** | Setiap akun punya database sendiri di HP dan ruang sendiri di cloud |
| 🔔 **Notifikasi push** | Notifikasi tagihan bisa langsung membuka halaman Pengeluaran wajib |
| 🎨 **Material You** | Warna aplikasi mengikuti wallpaper (Android 12+), dengan tema terang, gelap, atau ikut sistem |

## Tampilan

> Gambar di bawah mengikuti tema GitHub kamu. Ganti ke mode gelap untuk melihat versi gelapnya.

<table>
  <tr>
    <td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/03-beranda.webp"><img src="docs/images/terang/03-beranda.webp" alt="Beranda dengan saldo bulan ini, pengeluaran wajib, dan peringatan anggaran"></picture><br><b>Beranda</b></td>
    <td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/04-beranda-kategori.webp"><img src="docs/images/terang/04-beranda-kategori.webp" alt="Grafik donat dan daftar pengeluaran per kategori"></picture><br><b>Per kategori</b></td>
    <td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/05-transaksi.webp"><img src="docs/images/terang/05-transaksi.webp" alt="Daftar transaksi yang dikelompokkan per hari"></picture><br><b>Transaksi</b></td>
    <td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/09-anggaran.webp"><img src="docs/images/terang/09-anggaran.webp" alt="Anggaran per kategori dengan persentase terpakai"></picture><br><b>Anggaran</b></td>
  </tr>
  <tr>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/10-pengeluaran-wajib.webp"><img src="docs/images/terang/10-pengeluaran-wajib.webp" alt="Daftar tagihan bulanan dengan status lunas dan tombol bayar"></picture><br><b>Pengeluaran wajib</b></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/06-tambah-transaksi-usd.webp"><img src="docs/images/terang/06-tambah-transaksi-usd.webp" alt="Form transaksi 10 USD dengan hasil konversi ke rupiah"></picture><br><b>Konversi mata uang</b></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/07-kategori-baru.webp"><img src="docs/images/terang/07-kategori-baru.webp" alt="Membuat kategori baru dengan memilih ikon"></picture><br><b>Kategori baru</b></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/08-detail-transaksi.webp"><img src="docs/images/terang/08-detail-transaksi.webp" alt="Detail transaksi dengan nominal asli, kurs, dan status sinkron"></picture><br><b>Detail transaksi</b></td>
  </tr>
</table>

<details>
<summary><b>Lihat halaman masuk, daftar, dan pengaturan</b></summary>
<br>
<table>
  <tr>
    <td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/01-login.webp"><img src="docs/images/terang/01-login.webp" alt="Halaman masuk dengan email atau Google"></picture><br><b>Masuk</b></td>
    <td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/02-daftar.webp"><img src="docs/images/terang/02-daftar.webp" alt="Halaman daftar akun"></picture><br><b>Daftar</b></td>
    <td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gelap/11-pengaturan.webp"><img src="docs/images/terang/11-pengaturan.webp" alt="Pengaturan tema, mata uang default, dan akun"></picture><br><b>Pengaturan</b></td>
  </tr>
</table>
</details>

### Warnanya ikut wallpaper kamu

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/warna-gelap.webp">
  <img src="docs/images/warna-terang.webp" alt="Beranda KasKu dalam sepuluh warna Material You" width="100%">
</picture>

Di Android 11 ke bawah, KasKu memakai warna indigo bawaannya.

## Menjalankan aplikasi

**Yang dibutuhkan:** Flutter 3.50 (Dart 3.14) atau lebih baru, Android SDK, dan HP atau emulator Android dengan Google Play Services. Firebase baru dikonfigurasi untuk Android, jadi platform lain belum didukung.

```bash
git clone https://github.com/AkihikoSaburo/KasKu.git
cd KasKu
flutter pub get
flutter run
```

<details>
<summary><b>Memakai project Firebase sendiri</b></summary>
<br>

1. Buat project di [Firebase Console](https://console.firebase.google.com). Aktifkan **Authentication** (Email/Password dan Google) serta **Cloud Firestore**.
2. Hubungkan aplikasi dengan project itu:

   ```bash
   flutterfire configure
   ```

3. Daftarkan SHA-1 komputermu di *Project settings → Your apps*, lalu unduh ulang `google-services.json` ke `android/app/`. Tanpa langkah ini, masuk dengan Google gagal.

   ```bash
   cd android && ./gradlew signingReport
   ```

4. Pasang Security Rules:

   ```bash
   firebase deploy --only firestore:rules --project <id-project>
   ```

</details>

<details>
<summary><b>Build versi rilis</b></summary>
<br>

Salin `android/key.properties.example` menjadi `android/key.properties`, lalu isi dengan data keystore. File ini tidak ikut ke Git. Kalau tidak ada, build rilis memakai debug key.

```bash
flutter build apk --release         # APK
flutter build appbundle --release   # AAB untuk Play Store
```

</details>

## Pengujian

```bash
flutter analyze
flutter test                                                      # unit + widget
flutter test integration_test/app_test.dart -d <id-perangkat>     # integration
```

| Jenis | Jumlah | Cakupan |
|---|:---:|---|
| Unit test | 124 | Model, state, REST API, SQLite, autentikasi, sinkronisasi |
| Widget test | 29 | Alur halaman, pemilih kategori, layar kecil, keyboard terbuka |
| Integration test | 1 | Menambah transaksi sampai saldo berubah dan muncul di daftar |

Semua test berjalan tanpa Firebase dan tanpa internet, karena layanan aslinya diganti dengan versi tiruan.

## Arsitektur

UI hanya berbicara dengan *state*, dan state hanya mengenal *interface* repository atau service. Implementasi aslinya dipilih di satu tempat, [`lib/main.dart`](lib/main.dart).

```mermaid
flowchart LR
    UI["Halaman & widget"] --> State["State<br/>(Provider)"]
    State --> Repo["Repository"]
    Repo --> DB[("SQLite<br/>satu file per akun")]
    DB <--> Sync["SyncController"]
    Sync <--> FS[("Cloud Firestore")]
    State --> Auth["Firebase Auth"]
    UI --> API["REST API<br/>kurs & laporan"]
    FCM["Firebase Cloud Messaging"] --> UI
```

### Dari draf sampai tersinkron

```mermaid
sequenceDiagram
    actor P as Pengguna
    participant A as KasKu
    participant S as SQLite
    participant F as Firestore
    P->>A: Simpan transaksi (offline)
    A->>S: Simpan sebagai draft
    A-->>P: Langsung tampil di daftar
    Note over A,F: Internet kembali
    A->>S: Ambil semua draft
    A->>F: Kirim ke users/{uid}/transactions
    F-->>A: Diterima server
    A->>S: Tandai synced
```

Pengiriman yang gagal dicoba lagi secara otomatis. ID transaksi dibuat di HP (UUID), jadi pengiriman ulang tidak membuat data ganda.

<details>
<summary><b>Struktur folder</b></summary>

```text
lib/
├── main.dart        # Memilih implementasi: Firebase, SQLite, preferensi
├── app.dart         # Semua Provider dan MaterialApp
├── auth_gate.dart   # Menampilkan halaman masuk atau Beranda
├── models/          # Transaksi, kategori, anggaran, tagihan, kurs
├── pages/           # Halaman aplikasi
├── services/        # Interface, Firebase, REST API, sinkronisasi
├── state/           # ChangeNotifier
├── storage/         # SQLite dan shared_preferences
├── theme.dart       # Material 3 dan warna dinamis
├── utils/           # Format rupiah, validasi, ikon kategori
└── widgets/         # Komponen bersama
```

</details>

<details>
<summary><b>Teknologi yang dipakai</b></summary>
<br>

| Kebutuhan | Paket |
|---|---|
| State management | `provider` |
| Penyimpanan lokal | `sqflite`, `shared_preferences` |
| Akun dan cloud | `firebase_auth`, `google_sign_in`, `cloud_firestore` |
| Notifikasi | `firebase_messaging` |
| Jaringan | `http`, `connectivity_plus` |
| Tampilan | `material_ui`, `dynamic_color`, font Plus Jakarta Sans |
| Format dan ID | `intl`, `uuid` |

</details>

## Endpoint API

| Metode | Endpoint | Kegunaan |
|:---:|---|---|
| `GET` | `https://open.er-api.com/v6/latest/{BASE}` | Kurs terbaru untuk konversi ke rupiah, tanpa API key |
| `POST` | `https://jsonplaceholder.typicode.com/posts` | Mengirim laporan bulanan dari Beranda. Ini server simulasi, jadi laporannya tidak benar-benar disimpan |

Keduanya punya batas waktu 10 detik. Kalau gagal, aplikasi menampilkan pesan dan tombol **Coba lagi**.

## Struktur data

### SQLite

Setiap akun punya file sendiri, `kasku_<uid>.db`.

```mermaid
erDiagram
    recurring_expenses ||--o{ recurring_payments : "dibayar tiap bulan"
    transactions ||--o| recurring_payments : "bukti bayar"
    categories |o--o{ transactions : ""
    categories |o--o{ budgets : ""
    categories |o--o{ recurring_expenses : ""

    transactions {
        TEXT id PK
        REAL amount "nominal asli"
        TEXT currency
        REAL amountIdr "hasil konversi"
        TEXT categoryId
        TEXT type "income atau expense"
        INTEGER date
        TEXT note
        TEXT syncStatus "draft atau synced"
        INTEGER updatedAt
    }
    categories {
        TEXT id PK
        TEXT name
        TEXT type
        INTEGER iconCodePoint
        INTEGER colorIndex
        INTEGER archived
    }
    budgets {
        TEXT id PK
        TEXT categoryId
        INTEGER year
        INTEGER month
        REAL limit
    }
    recurring_expenses {
        TEXT id PK
        TEXT name
        REAL amount
        TEXT categoryId
        INTEGER dueDay
        TEXT note
        INTEGER active
    }
    recurring_payments {
        TEXT recurringId PK, FK
        INTEGER year PK
        INTEGER month PK
        TEXT transactionId
    }
    pending_docs {
        INTEGER seq PK
        TEXT collection
        TEXT docId
    }
```

- `categories` hanya berisi kategori buatan pengguna. Kategori bawaan ada di kode.
- `pending_docs` adalah antrean anggaran, tagihan, dan kategori yang belum terkirim ke cloud.
- Hanya `recurring_payments.recurringId` yang memakai *foreign key* di database. Hubungan lainnya dijaga oleh aplikasi.

Tema dan mata uang default disimpan di `shared_preferences`.

### Cloud Firestore

```text
users/{uid}                                    fcmToken, fcmTokenUpdatedAt
├── transactions/{id}                          transaksi
├── categories/{id}                            kategori buatan sendiri
├── budgets/{tahun-bulan-kategori}             anggaran
├── recurring_expenses/{id}                    tagihan rutin
└── recurring_payments/{idTagihan_tahun-bulan} status lunas per bulan
```

Kartu cloud di Pengaturan memantau `transactions` secara realtime dengan `StreamBuilder` ([`cloud_sync_card.dart`](lib/widgets/cloud_sync_card.dart)).

Isi dokumennya sama dengan kolom SQLite. Bedanya, tanggal disimpan sebagai teks ISO 8601 dan nilai ya/tidak sebagai boolean. [`firestore.rules`](firestore.rules) memastikan pengguna hanya bisa membuka datanya sendiri dan menolak dokumen yang isinya tidak sesuai.

## Keterbatasan

- Transaksi yang dihapus saat offline belum ikut terhapus di cloud.
- Kartu cloud di Pengaturan sudah realtime, tetapi daftar transaksi, anggaran, dan tagihan dibaca dari SQLite supaya tetap tampil saat offline. Perubahan dari HP lain baru masuk ke daftar itu saat aplikasi dibuka atau setelah masuk.
- Data yang dihapus di HP lain tidak ikut terhapus di HP ini.

## Tim

| | Anggota | Bagian utama |
|:---:|---|---|
| <img src="https://github.com/AkihikoSaburo.png?size=96" width="48" alt=""> | **M. Surya Saputra**<br>[@AkihikoSaburo](https://github.com/AkihikoSaburo) | Desain ulang Material You, SQLite dan preferensi, setup Firebase, login Google, database per akun, pemulihan data dari cloud, sinkronisasi anggaran dan tagihan, kategori sendiri |
| <img src="https://github.com/KimbaGit.png?size=96" width="48" alt=""> | **Misbah Ramadani**<br>[@KimbaGit](https://github.com/KimbaGit) | Fondasi aplikasi (model, halaman awal, Provider, REST API), pengeluaran wajib, login email, Firestore dan Security Rules, sinkronisasi offline, notifikasi, integration test, konfigurasi rilis |

Dibuat untuk proyek akhir mata kuliah **Pemrograman Mobile**, semester 5.

## Lisensi

[MIT](LICENSE) © 2026 AkihikoSaburo. Font Plus Jakarta Sans memakai [SIL Open Font License 1.1](assets/fonts/OFL.txt).
