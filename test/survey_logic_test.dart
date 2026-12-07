import 'package:flutter_test/flutter_test.dart';
import 'package:onayliyorum_flutter_app_widget/onayliyorum_flutter_app_widget.dart';
import 'package:onayliyorum_flutter_app_widget/src/survey_logic.dart';

OnayliyorumQuestion _question(int id, {String type = 'RATING', OnayliyorumCondition? condition, int? parent, bool group = false}) =>
    OnayliyorumQuestion(
      id: id,
      isGroup: group,
      question: 'Soru $id',
      answerType: type,
      isRequired: true,
      parentGroupId: parent,
      condition: condition,
    );

OnayliyorumCondition _when(int source, String operator, [String? value, String? secondary]) =>
    OnayliyorumCondition(sourceQuestionId: source, operator: operator, value: value, secondaryValue: secondary);

void main() {
  test('hasAnswer: boş metin ve boş seçim cevap sayılmaz', () {
    expect(hasAnswer(null), isFalse);
    expect(hasAnswer('  '), isFalse);
    expect(hasAnswer(<String>[]), isFalse);
    expect(hasAnswer('a'), isTrue);
    expect(hasAnswer(0), isTrue);
    expect(hasAnswer(false), isTrue);
    expect(hasAnswer(['x']), isTrue);
  });

  test('matchesCondition: web widget ile aynı karşılaştırmalar', () {
    expect(matchesCondition(_when(1, 'EQUALS', '5'), 5), isTrue);
    expect(matchesCondition(_when(1, 'EQUALS', 'true'), true), isTrue);
    expect(matchesCondition(_when(1, 'NOT_EQUALS', '5'), 4), isTrue);
    expect(matchesCondition(_when(1, 'LESS_THAN_OR_EQUAL', '3'), 3), isTrue);
    expect(matchesCondition(_when(1, 'GREATER_THAN', '3'), 3), isFalse);
    expect(matchesCondition(_when(1, 'BETWEEN', '2', '4'), 3), isTrue);
    expect(matchesCondition(_when(1, 'BETWEEN', '2', '4'), 5), isFalse);
    expect(matchesCondition(_when(1, 'CONTAINS', 'b'), ['a', 'b']), isTrue);
    expect(matchesCondition(_when(1, 'NOT_CONTAINS', 'c'), ['a', 'b']), isTrue);
    // Türkçe küçük harf: "KARGO" içinde "kargo", "IŞIK" içinde "ışık".
    expect(matchesCondition(_when(1, 'CONTAINS', 'kargo'), 'KARGO gecikti'), isTrue);
    expect(matchesCondition(_when(1, 'CONTAINS', 'ışık'), 'IŞIK yok'), isTrue);
    expect(matchesCondition(_when(1, 'ANSWERED'), null), isFalse);
    expect(matchesCondition(_when(1, 'NOT_ANSWERED'), null), isTrue);
    expect(matchesCondition(_when(1, 'EQUALS', '5'), null), isFalse);
  });

  test('visibleQuestionIds: koşullu soru ve grup', () {
    final questions = [
      _question(1),
      _question(2, type: 'FREE_TEXT', condition: _when(1, 'LESS_THAN_OR_EQUAL', '3')),
      _question(3, group: true, condition: _when(1, 'GREATER_THAN', '3')),
      _question(4, type: 'YES_NO', parent: 3),
    ];
    expect(visibleQuestionIds(questions, {}), {1});
    expect(visibleQuestionIds(questions, {1: 2}), {1, 2});
    expect(visibleQuestionIds(questions, {1: 5}), {1, 3, 4});
  });

  test('answerPayload: gizlenen sorunun cevabı gönderilmez, metin kırpılır', () {
    final questions = [
      _question(1),
      _question(2, type: 'FREE_TEXT', condition: _when(1, 'LESS_THAN_OR_EQUAL', '3')),
    ];
    expect(answerPayload(questions, {1: 2, 2: '  geç geldi  '}), [
      {'questionId': 1, 'value': 2},
      {'questionId': 2, 'value': 'geç geldi'},
    ]);
    // 1. soru 5 olunca 2. soru gizlenir; önceden yazılan metin gönderilmez.
    expect(answerPayload(questions, {1: 5, 2: 'geç geldi'}), [
      {'questionId': 1, 'value': 5},
    ]);
  });
}
