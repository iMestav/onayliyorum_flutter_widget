import 'package:shared_preferences/shared_preferences.dart';

// hideAfterAnswer: soru balonu cevaplandıktan sonra o cihazda tekrar gösterilmez (web widget'ındaki localStorage karşılığı).
const String _prefix = 'onayliyorum:answered:';

String _key(String widgetKey, int surveyId) => '$_prefix$widgetKey:$surveyId';

Future<bool> wasAnsweredOnDevice(String widgetKey, int surveyId) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    return preferences.containsKey(_key(widgetKey, surveyId));
  } catch (_) {
    // Depolamaya erişilemezse balon gösterilir; sunucu aynı işlem için ikinci cevabı zaten reddeder.
    return false;
  }
}

Future<void> markAnsweredOnDevice(String widgetKey, int surveyId) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_key(widgetKey, surveyId), DateTime.now().millisecondsSinceEpoch);
  } catch (_) {
    // Kaydedilemese de akış etkilenmez.
  }
}

/// Cihazdaki "cevaplandı" kayıtlarını siler; [widgetKey] verilmezse hepsini.
Future<void> clearAnsweredOnDevice([String? widgetKey]) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    final prefix = widgetKey == null ? _prefix : '$_prefix${widgetKey.trim()}:';
    for (final key in preferences.getKeys().where((key) => key.startsWith(prefix)).toList()) {
      await preferences.remove(key);
    }
  } catch (_) {
    // Depolamaya erişilemezse yapılacak bir şey yok.
  }
}
