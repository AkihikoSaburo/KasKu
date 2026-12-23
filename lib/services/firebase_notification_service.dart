import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import 'notification_service.dart';

/// Handler notifikasi saat aplikasi di background/terminated.
///
/// Harus fungsi TOP-LEVEL dengan `@pragma('vm:entry-point')`, karena
/// dijalankan di isolate terpisah. Notifikasi dengan judul/isi sudah
/// ditampilkan sistem Android secara otomatis; handler ini hanya mencatat.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('Notifikasi diterima di background: ${message.messageId}');
}

/// [NotificationService] berbasis Firebase Cloud Messaging.
class FirebaseNotificationService implements NotificationService {
  FirebaseNotificationService(this._messaging, this._firestore);

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  final List<StreamSubscription<Object?>> _subs = [];

  @override
  Future<void> start({
    required String uid,
    required void Function(AppNotification notification) onNotification,
  }) async {
    await stop();

    // Android 13+: memunculkan dialog izin (butuh POST_NOTIFICATIONS di
    // AndroidManifest.xml). Android 12 ke bawah langsung diizinkan.
    final settings = await _messaging.requestPermission();
    debugPrint('Izin notifikasi: ${settings.authorizationStatus}');

        // Token perangkat disimpan di users/{uid}.fcmToken, dan diperbarui saat
    // token berganti.
    //
    // getToken()/onTokenRefresh sengaja tetap dipakai walau deprecated:
    // penggantinya (register()/onRegistered, berbasis FID) mati secara default
    // di Android, mematikan getToken() bila dinyalakan, dan "Send test message"
    // di Firebase Console meminta token FCM.
    // ignore: deprecated_member_use
    final token = await _messaging.getToken();
    if (token != null) _saveToken(uid, token);
    // ignore: deprecated_member_use
    _subs.add(_messaging.onTokenRefresh.listen((t) => _saveToken(uid, t)));

    // Foreground.
    _subs.add(FirebaseMessaging.onMessage.listen(
      (m) => onNotification(_map(m, NotificationOrigin.foreground)),
    ));
    // Background → diketuk.
    _subs.add(FirebaseMessaging.onMessageOpenedApp.listen(
      (m) => onNotification(_map(m, NotificationOrigin.openedFromBackground)),
    ));
    // Terminated → aplikasi dibuka lewat notifikasi.
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      onNotification(_map(initial, NotificationOrigin.openedFromTerminated));
    }
  }

  @override
  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  /// Tidak di-await: saat offline, `set()` Firestore baru selesai setelah
  /// online, dan itu tidak boleh menahan aplikasi.
  void _saveToken(String uid, String token) {
    _firestore
        .collection('users')
        .doc(uid)
        .set({
          'fcmToken': token,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true))
        .catchError((Object e) => debugPrint('Gagal menyimpan token FCM: $e'));
    debugPrint('Token FCM: $token');
  }

  static AppNotification _map(RemoteMessage m, NotificationOrigin origin) =>
      AppNotification(
        origin: origin,
        title: m.notification?.title,
        body: m.notification?.body,
        data: m.data,
      );
}
