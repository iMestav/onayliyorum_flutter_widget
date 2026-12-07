import 'models.dart';

// Soru balonunun soru akışı: web widget'ındaki bubbleTab.ts ve backend'deki matchesCondition ile aynı kurallar.

/// Cevap verilmiş sayılır mı: boş metin ve boş seçim cevap değildir.
bool hasAnswer(Object? value) {
  if (value is List) return value.isNotEmpty;
  if (value is String) return value.trim().isNotEmpty;
  return value is num || value is bool;
}

// JavaScript'teki Number(value) karşılığı; sayıya çevrilemeyen değer NaN olur.
double _number(Object? value) {
  if (value is num) return value.toDouble();
  if (value is bool) return value ? 1 : 0;
  if (value is String) {
    final text = value.trim();
    return text.isEmpty ? 0 : double.tryParse(text) ?? double.nan;
  }
  return double.nan;
}

String _text(Object? value) => value is double && value == value.truncateToDouble() ? value.toInt().toString() : '$value';

// toLocaleLowerCase('tr'): I → ı, İ → i.
String _lowerTr(String value) => value.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

bool matchesCondition(OnayliyorumCondition condition, Object? value) {
  final answered = hasAnswer(value);
  if (condition.operator == 'ANSWERED') return answered;
  if (condition.operator == 'NOT_ANSWERED') return !answered;
  if (!answered) return false;
  final expected = condition.value ?? '';
  final actualNumber = _number(value);
  final expectedNumber = _number(expected);
  switch (condition.operator) {
    case 'EQUALS':
      return _text(value) == expected;
    case 'NOT_EQUALS':
      return _text(value) != expected;
    case 'GREATER_THAN':
      return actualNumber > expectedNumber;
    case 'GREATER_THAN_OR_EQUAL':
      return actualNumber >= expectedNumber;
    case 'LESS_THAN':
      return actualNumber < expectedNumber;
    case 'LESS_THAN_OR_EQUAL':
      return actualNumber <= expectedNumber;
    case 'BETWEEN':
      return actualNumber >= expectedNumber && actualNumber <= _number(condition.secondaryValue);
    case 'CONTAINS':
      return value is List ? value.map(_text).contains(expected) : _lowerTr(_text(value)).contains(_lowerTr(expected));
    case 'NOT_CONTAINS':
      return value is List ? !value.map(_text).contains(expected) : !_lowerTr(_text(value)).contains(_lowerTr(expected));
    default:
      return false;
  }
}

/// Verilen cevaplara göre görünen soru id'leri (grup ve koşullar dahil), anket sırasıyla.
Set<int> visibleQuestionIds(List<OnayliyorumQuestion> questions, Map<int, Object?> answers) {
  final visible = <int>{};
  for (final question in questions) {
    final parentVisible = question.parentGroupId == null || visible.contains(question.parentGroupId);
    final condition = question.condition;
    final conditionVisible = condition == null ||
        (visible.contains(condition.sourceQuestionId) && matchesCondition(condition, answers[condition.sourceQuestionId]));
    if (parentVisible && conditionVisible) visible.add(question.id);
  }
  return visible;
}

/// Gönderilecek cevaplar: yalnızca görünen ve cevaplanmış sorular; metinler kırpılır.
List<Map<String, Object?>> answerPayload(List<OnayliyorumQuestion> questions, Map<int, Object?> answers) {
  final visible = visibleQuestionIds(questions, answers);
  return [
    for (final question in questions)
      if (!question.isGroup && visible.contains(question.id) && hasAnswer(answers[question.id]))
        {
          'questionId': question.id,
          'value': answers[question.id] is String ? (answers[question.id] as String).trim() : answers[question.id],
        },
  ];
}
