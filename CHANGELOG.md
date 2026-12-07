## 0.2.0

* `OnayliyorumBubbleTab`: panelde "Soru balonu" tasarımı seçilen mobil widget'lar için ekran kenarında logolu sekme,
  soru balonu ve soru soru cevaplanan kart (web widget'ındaki soru balonuyla aynı tasarım). Gönderimden sonra sekme
  ekranda kalır; `hideAfterAnswer: true` ile cevaplandıktan sonra o cihazda gösterilmez (`Onayliyorum.resetAnswered`).
* `OnayliyorumApi.submitAnswers`; `OnayliyorumSurvey` soru balonu tasarımında soruları ve teşekkür metinlerini de taşır.
* Yeni hata kodu: `unsupportedDesign`.
* API adresi geliştirme için `--dart-define=ONAYLIYORUM_API=...` ile değiştirilebilir.
* Yeni bağımlılık: `shared_preferences`.

## 0.1.2

* Kapanma bildirimi kaldırıldı; panelde yalnızca gösterim ve cevap sayılır.

## 0.1.1

* Kapanma sayacı: anket cevap gönderilmeden kapatıldığında panele bildirilir.
* Widget anahtarı artık paneldeki Mobil Widget'lar sayfasından alınır.

## 0.1.0

* Proje iskeleti.
* Widget verisini key ile çeken veri katmanı.
* `OnayliyorumSurveyView`: anketi WebView içinde gösterir.
* Anket sayfasıyla köprü: `onCompleted` ve `autoHeight`.
* `Onayliyorum.showSurvey`: anketi pencerede açar, tamamlanınca kendiliğinden kapanır. `Onayliyorum.preload`.
* Anket dışındaki bağlantılar cihazın tarayıcısında açılır.
* Gösterim sayacı panele gönderilir (`trackImpression`).
* `user`: cevabı müşteriye ve işleme bağlar; aynı işlem için ikinci kez anket açılmaz. `transaction` isteğe bağlıdır.
