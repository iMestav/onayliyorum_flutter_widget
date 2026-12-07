import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:onayliyorum_flutter_app_widget/onayliyorum_flutter_app_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'wgt_abcDEF1234';

Map<String, dynamic> _widget({String design = 'bubbleTab', Map<String, dynamic>? options}) => {
      'message': 'Success',
      'status': 200,
      'data': {
        'key': _key,
        'kind': 'SURVEY',
        'design': design,
        'theme': 'light',
        'options': options ?? {'position': 'right', 'delaySeconds': 0, 'bubbleText': 'Nerede takıldınız?'},
        'firm': {'name': 'Örnek Firma', 'logoUrl': null},
        'rating': {'average': 0, 'count': 0},
        'survey': {
          'id': 32,
          'title': 'Destek anketi',
          'embedUrl': 'https://onayliyorum.app/survey-question-answer?surveyId=32&widget=$_key&embed=1',
          if (design == 'bubbleTab') ...{
            'successTitle': null,
            'successMessage': null,
            'questions': [
              {
                'id': 1, 'kind': 'QUESTION', 'question': 'Bizi ne kadar önerirsiniz?', 'answerType': 'NPS', 'isRequired': true,
                'minRate': 0, 'maxRate': 10, 'parentGroupId': null, 'options': [], 'condition': null,
              },
              {
                'id': 2, 'kind': 'QUESTION', 'question': 'Ne yaşadınız?', 'answerType': 'FREE_TEXT', 'isRequired': true,
                'minRate': 1, 'maxRate': 5, 'parentGroupId': null, 'options': [],
                'condition': {'sourceQuestionId': 1, 'operator': 'LESS_THAN_OR_EQUAL', 'value': '6', 'secondaryValue': null},
              },
            ],
          },
        },
      },
    };

http.Response _json(Object body, int status) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

class _Backend {
  _Backend({this.design = 'bubbleTab', this.options});

  final String design;
  final Map<String, dynamic>? options;
  final List<http.Request> requests = [];

  late final OnayliyorumApi api = OnayliyorumApi(
    client: MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET') return _json(_widget(design: design, options: options), 200);
      if (request.url.path.endsWith('/answers')) return _json({'status': 200, 'data': {}}, 200);
      return http.Response('', 204);
    }),
  );

  List<Map<String, dynamic>> get answers => requests
      .where((request) => request.url.path.endsWith('/answers'))
      .map((request) => jsonDecode(request.body) as Map<String, dynamic>)
      .toList();
}

Widget _app(_Backend backend, {ValueChanged<OnayliyorumException>? onError, VoidCallback? onCompleted, bool hideAfterAnswer = false}) =>
    MaterialApp(
      home: OnayliyorumBubbleTab(
        widgetKey: _key,
        api: backend.api,
        onError: onError,
        onCompleted: onCompleted,
        hideAfterAnswer: hideAfterAnswer,
        child: const Scaffold(body: Center(child: Text('Ekran'))),
      ),
    );

void _phone(WidgetTester tester, {double width = 320, double height = 568, double keyboard = 0}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  tester.view.padding = const FakeViewPadding(top: 20, bottom: 20);
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
}

// Kart, balon ve sekme ekranın içinde mi (kapat düğmesi dahil).
void _expectInside(WidgetTester tester, Finder finder) {
  final screen = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  for (final element in finder.evaluate()) {
    final box = element.renderObject! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    expect(screen.contains(rect.topLeft) && screen.contains(rect.bottomRight - const Offset(0.01, 0.01)), isTrue,
        reason: '$rect ekranın dışına taşıyor ($screen)');
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('hideAfterAnswer: gönderim → teşekkür → widget kapanır, cihazda tekrar gösterilmez', (tester) async {
    _phone(tester);
    final backend = _Backend();
    var completed = 0;
    await tester.pumpWidget(_app(backend, onCompleted: () => completed++, hideAfterAnswer: true));
    await tester.pumpAndSettle();

    expect(find.text('Nerede takıldınız?'), findsOneWidget);
    _expectInside(tester, find.text('Nerede takıldınız?'));
    await tester.tap(find.text('Nerede takıldınız?'));
    await tester.pumpAndSettle();

    // NPS: 0-10, koşullu ikinci soru henüz görünmüyor (ilerleme yazısı yok).
    expect(find.text('Bizi ne kadar önerirsiniz?'), findsOneWidget);
    expect(find.text('Hiç olası değil'), findsOneWidget);
    expect(find.text('Gönder'), findsOneWidget);
    _expectInside(tester, find.text('Gönder'));
    _expectInside(tester, find.bySemanticsLabel('Kapat'));

    // 4 seçilince koşullu soru açılır: "Devam" ve "1 / 2".
    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();

    expect(find.text('Ne yaşadınız?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Kargo geç geldi  ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gönder'));
    await tester.pumpAndSettle();

    expect(backend.answers, [
      {
        'surveyId': 32,
        'widgetKey': _key,
        'referanceNumber': '',
        'answers': [
          {'questionId': 1, 'value': 4},
          {'questionId': 2, 'value': 'Kargo geç geldi'},
        ],
      },
    ]);
    expect(find.text('Teşekkürler!'), findsOneWidget);
    expect(completed, 1);

    await tester.pump(const Duration(milliseconds: 2800));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Teşekkürler!'), findsNothing);
    expect(find.bySemanticsLabel('Nerede takıldınız?'), findsNothing);
    expect(find.text('Ekran'), findsOneWidget);

    // Aynı cihazda tekrar gösterilmez.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(_Backend(), hideAfterAnswer: true));
    await tester.pumpAndSettle();
    expect(find.text('Nerede takıldınız?'), findsNothing);

    // resetAnswered sonrası yeniden gösterilir.
    await tester.pumpWidget(const SizedBox());
    await Onayliyorum.resetAnswered(_key);
    await tester.pumpWidget(_app(_Backend(), hideAfterAnswer: true));
    await tester.pumpAndSettle();
    expect(find.text('Nerede takıldınız?'), findsOneWidget);
  });

  testWidgets('varsayılan: gönderimden sonra sekme kalır, anket baştan başlar ve yeniden cevaplanabilir', (tester) async {
    _phone(tester);
    final backend = _Backend();
    await tester.pumpWidget(_app(backend));
    await tester.pumpAndSettle();

    Future<void> answer(String rate) async {
      await tester.tap(find.bySemanticsLabel('Nerede takıldınız?').first);
      await tester.pumpAndSettle();
      expect(find.text('Bizi ne kadar önerirsiniz?'), findsOneWidget);
      // Önceki cevap seçili kalmamalı: Gönder pasif (zorunlu soru).
      expect(find.text('Gönder'), findsOneWidget);
      await tester.tap(find.text(rate));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle();
      expect(find.text('Teşekkürler!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2800));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Teşekkürler!'), findsNothing);
    }

    await answer('9');
    // Sekme ekranda kalır; ikinci kez cevaplanabilir.
    expect(find.bySemanticsLabel('Nerede takıldınız?'), findsWidgets);
    await answer('10');
    expect(backend.answers.map((body) => body['answers']), [
      [{'questionId': 1, 'value': 9}],
      [{'questionId': 1, 'value': 10}],
    ]);

    // Uygulama yeniden açıldığında da gösterilir.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(_Backend()));
    await tester.pumpAndSettle();
    expect(find.text('Nerede takıldınız?'), findsOneWidget);
  });

  testWidgets('kapat: kart kapanır, sekme kalır, balon tekrar çıkmaz', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app(_Backend()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nerede takıldınız?'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Kapat'));
    await tester.pumpAndSettle();
    expect(find.text('Bizi ne kadar önerirsiniz?'), findsNothing);
    expect(find.text('Nerede takıldınız?'), findsNothing);
    // Sekmeye dokununca kart yeniden açılır.
    await tester.tap(find.bySemanticsLabel('Nerede takıldınız?'));
    await tester.pumpAndSettle();
    expect(find.text('Bizi ne kadar önerirsiniz?'), findsOneWidget);
  });

  testWidgets('küçük ekran + klavye: kart, düğmeler ve kapat ekranın içinde', (tester) async {
    _phone(tester, width: 320, height: 568, keyboard: 260);
    await tester.pumpWidget(_app(_Backend(options: {'position': 'left', 'delaySeconds': 0, 'bubbleText': 'Uzun bir balon metni ' * 4})));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.textContaining('Uzun bir balon'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    _expectInside(tester, find.text('Gönder'));
    _expectInside(tester, find.bySemanticsLabel('Kapat'));
  });

  testWidgets('yatay telefon + klavye: taşma yok', (tester) async {
    _phone(tester, width: 812, height: 375, keyboard: 200);
    await tester.pumpWidget(_app(_Backend()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nerede takıldınız?'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    _expectInside(tester, find.text('Gönder'));
    _expectInside(tester, find.bySemanticsLabel('Kapat'));
  });

  testWidgets('soru balonu olmayan tasarım: sekme gösterilmez, onError çağrılır', (tester) async {
    _phone(tester);
    OnayliyorumException? error;
    await tester.pumpWidget(_app(_Backend(design: 'app'), onError: (value) => error = value));
    await tester.pumpAndSettle();
    expect(error?.code, OnayliyorumErrorCode.unsupportedDesign);
    expect(find.text('Ekran'), findsOneWidget);
    expect(find.text('Nerede takıldınız?'), findsNothing);
  });

  testWidgets('balon panelde ayarlanan gecikmeyle görünür', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app(_Backend(options: {'delaySeconds': 5, 'bubbleText': 'Merhaba'})));
    await tester.pumpAndSettle();
    expect(find.text('Merhaba'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Merhaba'), findsOneWidget);
  });
}
