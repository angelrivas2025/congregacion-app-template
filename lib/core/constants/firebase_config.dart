import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

/// Configuración de Firebase escogida según la plataforma.
///
/// IMPORTANTE (plantilla): este archivo NO contiene credenciales reales.
/// Completa los valores con los de tu proyecto Firebase o ejecuta
/// `flutterfire configure` (que genera `firebase_options.dart`).
/// Para no subir secretos al repositorio, mantén este archivo con
/// placeholders o mueve las claves a `lib/core/config/app_secrets.dart`
/// (gitignored) y léelas desde ahí.
class FirebaseConfig {
  FirebaseConfig._();

  /// Cliente de dispositivos móviles (Android). Reemplazar con valores reales.
  static const FirebaseOptions _android = FirebaseOptions(
    apiKey: "PLACEHOLDER_ANDROID_API_KEY",
    authDomain: "PLACEHOLDER.firebaseapp.com",
    projectId: "PLACEHOLDER_PROJECT_ID",
    storageBucket: "PLACEHOLDER_PROJECT_ID.firebasestorage.app",
    messagingSenderId: "PLACEHOLDER_SENDER_ID",
    appId: "PLACEHOLDER_ANDROID_APP_ID",
  );

  /// Cliente web del mismo proyecto. Reemplazar con valores reales.
  static const FirebaseOptions _web = FirebaseOptions(
    apiKey: "PLACEHOLDER_WEB_API_KEY",
    appId: "PLACEHOLDER_WEB_APP_ID",
    messagingSenderId: "PLACEHOLDER_SENDER_ID",
    projectId: "PLACEHOLDER_PROJECT_ID",
    authDomain: "PLACEHOLDER.firebaseapp.com",
    storageBucket: "PLACEHOLDER_PROJECT_ID.firebasestorage.app",
  );

  static FirebaseOptions get opciones => kIsWeb ? _web : _android;
}