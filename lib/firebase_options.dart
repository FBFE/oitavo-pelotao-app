import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }

    throw UnsupportedError(
      'DefaultFirebaseOptions are not configured for this platform.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyD1Fd3GdJK3hHYzMJhiFf8Uf54GK2Z9pYw',
    appId: '1:679318625581:web:52cf5f961958cb139147a4',
    messagingSenderId: '679318625581',
    projectId: 'oitavopelotaocfsd2023',
    authDomain: 'oitavopelotaocfsd2023.firebaseapp.com',
    storageBucket: 'oitavopelotaocfsd2023.firebasestorage.app',
  );
}
