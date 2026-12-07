/// GET /api/public/widgets/:key yanıtı (web widget ile aynı veri).
class OnayliyorumWidgetData {
  const OnayliyorumWidgetData({
    required this.key,
    required this.kind,
    required this.design,
    required this.theme,
    required this.options,
    required this.firm,
    required this.survey,
  });

  factory OnayliyorumWidgetData.fromJson(Map<String, dynamic> json) {
    final survey = json['survey'];
    return OnayliyorumWidgetData(
      key: json['key'] as String,
      kind: json['kind'] as String,
      design: json['design'] as String? ?? '',
      theme: json['theme'] as String? ?? 'light',
      options: Map<String, dynamic>.from(json['options'] as Map? ?? const {}),
      firm: OnayliyorumFirm.fromJson(Map<String, dynamic>.from(json['firm'] as Map? ?? const {})),
      survey: survey is Map ? OnayliyorumSurvey.fromJson(Map<String, dynamic>.from(survey)) : null,
    );
  }

  final String key;

  /// `SURVEY` ya da `RATING`.
  final String kind;
  final String design;

  /// `light` ya da `dark`.
  final String theme;
  final Map<String, dynamic> options;
  final OnayliyorumFirm firm;

  /// Yalnızca anket widget'larında doludur.
  final OnayliyorumSurvey? survey;

  bool get isSurvey => kind == 'SURVEY' && survey != null;

  /// Panelde "Soru balonu" tasarımı seçilmiş; [OnayliyorumBubbleTab] ile gösterilir.
  bool get isBubbleTab => isSurvey && design == 'bubbleTab' && (survey!.questions?.isNotEmpty ?? false);
}

class OnayliyorumFirm {
  const OnayliyorumFirm({required this.name, this.logoUrl});

  factory OnayliyorumFirm.fromJson(Map<String, dynamic> json) => OnayliyorumFirm(
        name: json['name'] as String? ?? '',
        logoUrl: json['logoUrl'] as String?,
      );

  final String name;
  final String? logoUrl;
}

class OnayliyorumSurvey {
  const OnayliyorumSurvey({
    required this.id,
    required this.title,
    required this.embedUrl,
    this.successTitle,
    this.successMessage,
    this.questions,
  });

  factory OnayliyorumSurvey.fromJson(Map<String, dynamic> json) {
    final questions = json['questions'];
    return OnayliyorumSurvey(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String? ?? '',
      embedUrl: Uri.parse(json['embedUrl'] as String),
      successTitle: json['successTitle'] as String?,
      successMessage: json['successMessage'] as String?,
      questions: questions is List
          ? questions.whereType<Map>().map((item) => OnayliyorumQuestion.fromJson(Map<String, dynamic>.from(item))).toList()
          : null,
    );
  }

  final int id;
  final String title;

  /// Anket sayfasının widget modundaki adresi; WebView'da açılır.
  final Uri embedUrl;

  /// Gönderimden sonraki teşekkür başlığı ve mesajı (yalnızca soru balonu tasarımında gelir).
  final String? successTitle;
  final String? successMessage;

  /// Soru balonu tasarımında kartta çizilecek sorular; diğer tasarımlarda `null`.
  final List<OnayliyorumQuestion>? questions;
}

/// Soru balonu kartında gösterilen soru ya da soru grubu (web widget'ındaki NativeQuestion).
class OnayliyorumQuestion {
  const OnayliyorumQuestion({
    required this.id,
    required this.isGroup,
    required this.question,
    required this.answerType,
    required this.isRequired,
    this.minRate = 1,
    this.maxRate = 5,
    this.parentGroupId,
    this.options = const [],
    this.condition,
  });

  factory OnayliyorumQuestion.fromJson(Map<String, dynamic> json) {
    final condition = json['condition'];
    final options = json['options'];
    return OnayliyorumQuestion(
      id: (json['id'] as num).toInt(),
      isGroup: json['kind'] == 'GROUP',
      question: json['question'] as String? ?? '',
      answerType: json['answerType'] as String? ?? '',
      isRequired: json['isRequired'] == true,
      minRate: (json['minRate'] as num?)?.toInt() ?? 1,
      maxRate: (json['maxRate'] as num?)?.toInt() ?? 5,
      parentGroupId: (json['parentGroupId'] as num?)?.toInt(),
      options: options is List
          ? options
              .whereType<Map>()
              .map((item) => OnayliyorumQuestionOption(value: '${item['value']}', label: '${item['label'] ?? item['value']}'))
              .toList()
          : const [],
      condition: condition is Map ? OnayliyorumCondition.fromJson(Map<String, dynamic>.from(condition)) : null,
    );
  }

  final int id;
  final bool isGroup;
  final String question;

  /// FREE_TEXT, RATING, NPS, CSAT, CES, YES_NO, SINGLE_CHOICE ya da MULTIPLE_CHOICE.
  final String answerType;
  final bool isRequired;
  final int minRate;
  final int maxRate;
  final int? parentGroupId;
  final List<OnayliyorumQuestionOption> options;

  /// Sorunun gösterilme koşulu (önceki bir sorunun cevabına göre).
  final OnayliyorumCondition? condition;
}

class OnayliyorumQuestionOption {
  const OnayliyorumQuestionOption({required this.value, required this.label});

  final String value;
  final String label;
}

class OnayliyorumCondition {
  const OnayliyorumCondition({required this.sourceQuestionId, required this.operator, this.value, this.secondaryValue});

  factory OnayliyorumCondition.fromJson(Map<String, dynamic> json) => OnayliyorumCondition(
        sourceQuestionId: (json['sourceQuestionId'] as num).toInt(),
        operator: json['operator'] as String? ?? '',
        value: json['value']?.toString(),
        secondaryValue: json['secondaryValue']?.toString(),
      );

  final int sourceQuestionId;
  final String operator;
  final String? value;
  final String? secondaryValue;
}
