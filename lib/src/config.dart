/// SDK sürümü; pubspec.yaml ile aynı tutulur.
const String onayliyorumSdkVersion = '0.2.0';

/// Widget verisinin ve olayların gönderildiği API adresi (web widget ile aynı).
///
/// Geliştirme sırasında yerel bir backend'e bağlanmak için:
/// `flutter run --dart-define=ONAYLIYORUM_API=http://localhost:5002`
const String onayliyorumApiBase = String.fromEnvironment('ONAYLIYORUM_API', defaultValue: 'https://api.onayliyorum.app');
