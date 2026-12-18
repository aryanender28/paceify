/// Override at build time: flutter run --dart-define=API_BASE_URL=http://192.168.1.20:4000/api
/// The default reaches the host machine from the Android emulator.
class ApiConstants {
  const ApiConstants._();

  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000/api',
  );

  static const timeout = Duration(seconds: 15);
}
