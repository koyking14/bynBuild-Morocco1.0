class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const oneSignalAppId = String.fromEnvironment('ONESIGNAL_APP_ID');
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseConfigured = firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseProjectId.isNotEmpty &&
      firebaseSenderId.isNotEmpty;
  static const apiConfigured = apiBaseUrl.isNotEmpty;
  static const pushConfigured = firebaseConfigured || oneSignalAppId.isNotEmpty;
}
