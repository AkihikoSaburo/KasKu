/// Asal notifikasi, sesuai 3 kondisi aplikasi.
enum NotificationOrigin {
  /// Aplikasi sedang dibuka (foreground): sistem TIDAK menampilkan
  /// notifikasi, jadi aplikasi menampilkannya sendiri (SnackBar).
  foreground,

  /// Aplikasi di background, pengguna mengetuk notifikasi.
  openedFromBackground,

  /// Aplikasi tertutup (terminated), dibuka lewat ketukan notifikasi.
  openedFromTerminated,
}

/// Notifikasi yang diteruskan ke UI.
class AppNotification {
  const AppNotification({
    required this.origin,
    this.title,
    this.body,
    this.data = const {},
  });

  final NotificationOrigin origin;
  final String? title;
  final String? body;

  /// Data tambahan dari Firebase Console (Additional options → Custom data),
  /// mis. `screen = pengeluaran-wajib`.
  final Map<String, dynamic> data;

  /// Halaman tujuan saat notifikasi diketuk.
  String? get screen => data['screen']?.toString();
}

/// Kontrak notifikasi push. `FirebaseNotificationService` (FCM) dipakai di
/// main.dart; di test nilainya null sehingga tidak ada plugin native.
abstract class NotificationService {
  /// Minta izin notifikasi, simpan token FCM ke `users/{uid}`, dan mulai
  /// mendengarkan notifikasi. [onNotification] dipanggil untuk notifikasi
  /// foreground dan notifikasi yang diketuk (background/terminated).
  Future<void> start({
    required String uid,
    required void Function(AppNotification notification) onNotification,
  });

  /// Berhenti mendengarkan (saat keluar akun).
  Future<void> stop();
}
