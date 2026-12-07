import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'answered_store.dart';
import 'api.dart';
import 'bubble_tab_fields.dart';
import 'bubble_tab_style.dart';
import 'errors.dart';
import 'models.dart';
import 'survey_logic.dart';
import 'user.dart';

/// Soru balonu: ekranın kenarında logolu bir sekme ve yanında ilk soruyu soran bir balon.
///
/// Dokununca anket sekmenin yanında (telefonda ekranın altında) açılan bir kartta soru soru cevaplanır;
/// gönderilince teşekkür gösterilir, kart kapanır ve sekme yeni bir cevap için ekranda kalır
/// ([hideAfterAnswer] ile cevaplandıktan sonra o cihazda hiç gösterilmemesi sağlanabilir).
/// Görünüm (tema, konum, renkler, metinler) paneldeki "Soru balonu" tasarımlı mobil widget'tan gelir.
///
/// ```dart
/// OnayliyorumBubbleTab(
///   widgetKey: 'wgt_XXXXXXXXXX',
///   child: Scaffold(...),
/// )
/// ```
class OnayliyorumBubbleTab extends StatefulWidget {
  const OnayliyorumBubbleTab({
    super.key,
    required this.widgetKey,
    required this.child,
    this.user,
    this.enabled = true,
    this.hideAfterAnswer = false,
    this.trackImpression = true,
    this.onCompleted,
    this.onError,
    this.api,
  });

  final String widgetKey;

  /// Sekmenin üzerinde duracağı ekran.
  final Widget child;

  /// Verilirse cevap o müşteriye bağlanır; müşteri anketi daha önce cevapladıysa sekme gösterilmez.
  final OnayliyorumUser? user;

  /// `false` ise sekme gösterilmez (ör. ödeme adımı gibi ekranlarda geçici olarak gizlemek için).
  final bool enabled;

  /// `true` ise anket gönderildikten sonra widget kapanır ve o cihazda bir daha gösterilmez
  /// (web'deki soru balonu gibi). Varsayılan: sekme ekranda kalır, müşteri istediği zaman yeniden yazabilir.
  final bool hideAfterAnswer;

  /// Gösterim sayacını panele gönderir.
  final bool trackImpression;

  /// Anket gönderildiğinde çağrılır.
  final VoidCallback? onCompleted;

  /// Widget yüklenemediğinde çağrılır; sekme bu durumda gösterilmez.
  final ValueChanged<OnayliyorumException>? onError;

  final OnayliyorumApi? api;

  @override
  State<OnayliyorumBubbleTab> createState() => _OnayliyorumBubbleTabState();
}

const Duration _thanksDuration = Duration(milliseconds: 2800);
const Curve _popCurve = Cubic(0.2, 0.8, 0.2, 1);

// Sekme ve balonun dikey konumu (-1 üst, 0 orta, 1 alt): ortanın ekran yüksekliğinin ~%30'u kadar altı.
const double _tabY = 0.6;

class _OnayliyorumBubbleTabState extends State<OnayliyorumBubbleTab> with TickerProviderStateMixin {
  OnayliyorumWidgetData? _data;
  OnayliyorumSession? _session;
  // Her yüklemede artar; eski yüklemelerin sonucu yok sayılır.
  int _loadId = 0;

  late final AnimationController _card = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  bool _cardOpen = false;
  bool _bubbleVisible = false;
  bool _bubbleDismissed = false;
  bool _finished = false;
  bool _fading = false;
  bool _removed = false;
  bool _impressionSent = false;
  Timer? _bubbleTimer;
  Timer? _closeTimer;

  final Map<int, Object?> _answers = {};
  final Map<int, TextEditingController> _texts = {};
  int? _currentId;
  bool _submitting = false;
  String? _error;

  OnayliyorumApi get _api => widget.api ?? OnayliyorumApi.instance;

  @override
  void initState() {
    super.initState();
    // Kapanma animasyonu bitince kart ağaçtan çıkarılır.
    _card.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && mounted) setState(() {});
    });
    _load();
  }

  @override
  void didUpdateWidget(OnayliyorumBubbleTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.widgetKey != widget.widgetKey || _userKey(oldWidget.user) != _userKey(widget.user)) {
      _reset();
      _load();
    } else if (!widget.enabled && _cardOpen) {
      _closeCard();
    }
  }

  @override
  void dispose() {
    _loadId++;
    _bubbleTimer?.cancel();
    _closeTimer?.cancel();
    _card.dispose();
    for (final controller in _texts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _userKey(OnayliyorumUser? user) => user == null ? '' : jsonEncode(user.toJson());

  void _reset() {
    _bubbleTimer?.cancel();
    _closeTimer?.cancel();
    _card.value = 0;
    for (final controller in _texts.values) {
      controller.dispose();
    }
    _texts.clear();
    _answers.clear();
    _data = null;
    _session = null;
    _cardOpen = false;
    _bubbleVisible = false;
    _bubbleDismissed = false;
    _finished = false;
    _fading = false;
    _removed = false;
    _impressionSent = false;
    _currentId = null;
    _submitting = false;
    _error = null;
  }

  Future<void> _load() async {
    final loadId = ++_loadId;
    try {
      final data = await _api.fetchSurveyWidget(widget.widgetKey);
      if (!data.isBubbleTab) {
        throw OnayliyorumException(
          OnayliyorumErrorCode.unsupportedDesign,
          'Bu widget panelde "Soru balonu" tasarımıyla ayarlanmamış (tasarım: ${data.design}). '
          'Alttan açılan pencere tasarımı için Onayliyorum.showSurvey kullanın.',
        );
      }
      if (widget.hideAfterAnswer && await wasAnsweredOnDevice(data.key, data.survey!.id)) {
        debugPrint('Onayliyorum: soru balonu gösterilmiyor; anket bu cihazda cevaplanmış (hideAfterAnswer). '
            'Yeniden göstermek için Onayliyorum.resetAnswered kullanın.');
        return;
      }
      OnayliyorumSession? session;
      final user = widget.user;
      if (user != null) {
        session = await _api.createSession(data.key, user);
        if (session.alreadyAnswered) {
          debugPrint('Onayliyorum: soru balonu gösterilmiyor; bu müşteri anketi bu işlem (transaction) için zaten cevaplamış.');
          return;
        }
      }
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _data = data;
        _session = session;
        _currentId = _steps.first.id;
      });
      _scheduleBubble();
    } on OnayliyorumException catch (error) {
      if (!mounted || loadId != _loadId) return;
      debugPrint('Onayliyorum: soru balonu gösterilmiyor. ${error.message}');
      widget.onError?.call(error);
    }
  }

  // --- Anket verisi ---

  OnayliyorumSurvey get _survey => _data!.survey!;
  List<OnayliyorumQuestion> get _questions => _survey.questions ?? const [];
  List<OnayliyorumQuestion> get _steps => _questions.where((question) => !question.isGroup).toList();
  String _option(String name) => '${_data?.options[name] ?? ''}'.trim();
  bool get _isLeft => _data?.options['position'] == 'left';
  String get _bubbleText => _option('bubbleText').isNotEmpty ? _option('bubbleText') : _steps.first.question;

  List<OnayliyorumQuestion> _visibleSteps() {
    final visible = visibleQuestionIds(_questions, _answers);
    return _steps.where((question) => visible.contains(question.id)).toList();
  }

  bool get _active => _data != null && !_removed && widget.enabled;

  // --- Akış ---

  void _scheduleBubble() {
    final delay = _data!.options['delaySeconds'];
    final seconds = delay is num ? math.max(delay.toInt(), 0) : 0;
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(Duration(seconds: seconds), () {
      if (mounted && !_cardOpen && !_finished && !_bubbleDismissed) setState(() => _bubbleVisible = true);
    });
  }

  void _trackImpression() {
    if (_impressionSent || !widget.trackImpression) return;
    _impressionSent = true;
    _api.sendEvent(_data!.key, OnayliyorumEvent.impression);
  }

  void _openCard() {
    if (_finished || _cardOpen) return;
    setState(() {
      _cardOpen = true;
      _bubbleVisible = false;
      _bubbleDismissed = true;
    });
    _card.forward();
    _api.sendEvent(_data!.key, OnayliyorumEvent.click);
  }

  // Cevaplamadan kapatma: kart kapanır, sekme kalır (balon tekrar gösterilmez).
  void _closeCard() {
    if (_finished) return _finish();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _cardOpen = false);
    _card.reverse();
  }

  // Cevaplandıktan sonra widget tamamen kapanır.
  // Gönderimden sonra kart kapanır. hideAfterAnswer ise widget da kapanır; değilse sekme kalır ve
  // anket bir sonraki açılış için baştan başlar.
  void _finish() {
    _closeTimer?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _cardOpen = false;
      _fading = widget.hideAfterAnswer;
    });
    _card.reverse();
    Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() {
        if (widget.hideAfterAnswer) {
          _removed = true;
          return;
        }
        _finished = false;
        _answers.clear();
        for (final controller in _texts.values) {
          controller.dispose();
        }
        _texts.clear();
        _currentId = _steps.first.id;
        _error = null;
      });
    });
  }

  void _setAnswer(int questionId, Object? value) {
    setState(() {
      _answers[questionId] = value;
      _error = null;
    });
  }

  void _goTo(int questionId) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _currentId = questionId;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final data = _data!;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      // Müşteri bilgisiyle her cevap kendi oturumuyla gönderilir; ilk cevaptan sonra yeni oturum açılır.
      final user = widget.user;
      if (user != null && _session == null) {
        final session = await _api.createSession(data.key, user);
        if (session.alreadyAnswered) {
          throw const OnayliyorumException(OnayliyorumErrorCode.invalidUser, 'Bu anketi zaten cevapladınız.');
        }
        _session = session;
      }
      await _api.submitAnswers(
        data.key,
        surveyId: _survey.id,
        answers: answerPayload(_questions, _answers),
        referenceNumber: _session?.referenceNumber,
      );
      _api.clearSessions();
      _session = null;
      if (widget.hideAfterAnswer) await markAnsweredOnDevice(data.key, _survey.id);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _finished = true;
      });
      widget.onCompleted?.call();
      _closeTimer = Timer(_thanksDuration, () {
        if (mounted) _finish();
      });
    } on OnayliyorumException catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = error.message;
        });
      }
    }
  }

  // --- Görünüm ---

  @override
  Widget build(BuildContext context) {
    if (!_active) return widget.child;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    // Şeffaf Material: yazılar uygulamanın yazı stilini alır, dokunuşlar alttaki ekrana geçer.
    final layer = Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(builder: (context, constraints) => _layer(context, constraints, reduceMotion)),
      ),
    );
    return PopScope(
      // Android geri tuşu önce kartı kapatır.
      canPop: !_cardOpen,
      onPopInvoked: (didPop) {
        if (!didPop && _cardOpen) _closeCard();
      },
      child: Stack(
        textDirection: TextDirection.ltr,
        children: [
          Positioned.fill(child: widget.child),
          Positioned.fill(child: layer),
        ],
      ),
    );
  }

  Widget _layer(BuildContext context, BoxConstraints constraints, bool reduceMotion) {
    final media = MediaQuery.maybeOf(context) ?? const MediaQueryData();
    final colors = BubbleTabColors.of(_data!);
    final size = constraints.biggest;
    final safe = media.padding;
    final keyboard = media.viewInsets.bottom;
    // Telefonda kart ekranın altında tam genişlikte açılır; tablette sekmenin yanında.
    final compact = size.width <= 600;
    final tabWidth = compact ? 48.0 : 56.0;
    final tabHeight = compact ? 52.0 : 60.0;
    final sideInset = _isLeft ? safe.left : safe.right;
    final gap = compact ? 12.0 : 16.0;

    if (!_impressionSent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _active) _trackImpression();
      });
    }

    final tab = AnimatedOpacity(
      opacity: _fading ? 0 : 1,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
      child: _Tab(
        colors: colors,
        width: tabWidth,
        height: tabHeight,
        left: _isLeft,
        label: _bubbleText,
        onTap: () => _cardOpen ? _closeCard() : _openCard(),
      ),
    );

    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        // Sekme ve balon: güvenli alanın ortasının biraz altında, kenara yapışık.
        Positioned(
          top: safe.top,
          bottom: safe.bottom,
          left: _isLeft ? sideInset : null,
          right: _isLeft ? null : sideInset,
          child: Align(alignment: Alignment(_isLeft ? -1 : 1, _tabY), child: tab),
        ),
        if (_bubbleVisible)
          Positioned(
            top: safe.top,
            bottom: safe.bottom,
            left: _isLeft ? sideInset + tabWidth + gap : null,
            right: _isLeft ? null : sideInset + tabWidth + gap,
            child: Align(
              alignment: Alignment(_isLeft ? -1 : 1, _tabY),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(0, math.min(260, size.width - sideInset - tabWidth - gap - 16))),
                child: _Bubble(colors: colors, text: _bubbleText, left: _isLeft, reduceMotion: reduceMotion, onTap: _openCard),
              ),
            ),
          ),
        _cardLayer(colors, size, safe, keyboard, compact, sideInset, tabWidth, reduceMotion),
      ],
    );
  }

  Widget _cardLayer(
    BubbleTabColors colors,
    Size size,
    EdgeInsets safe,
    double keyboard,
    bool compact,
    double sideInset,
    double tabWidth,
    bool reduceMotion,
  ) {
    if (!_cardOpen && _card.value == 0) return const SizedBox.shrink();
    // Kapat düğmesi kartın sağ üst köşesine taşar (web: telefonda -12 / -4, geniş ekranda -14 / -14).
    final overhang = compact ? const EdgeInsets.only(top: 12, right: 4) : const EdgeInsets.only(top: 14, right: 14);
    final bottom = math.max(keyboard, safe.bottom) + (compact ? 12 : 24);
    final top = safe.top + (compact ? 12 : 24);
    final maxHeight = math.max(0.0, size.height - top - bottom - overhang.top);

    final card = _Card(
      colors: colors,
      maxHeight: maxHeight,
      overhang: overhang,
      padding: compact ? const EdgeInsets.fromLTRB(20, 24, 20, 20) : const EdgeInsets.fromLTRB(28, 26, 28, 24),
      onClose: _closeCard,
      child: _finished ? _thanks(colors, reduceMotion) : _step(colors),
    );

    final animated = AnimatedBuilder(
      animation: _card,
      builder: (context, child) {
        final t = reduceMotion ? (_cardOpen ? 1.0 : 0.0) : _popCurve.transform(_card.value);
        final offset = compact ? Offset(0, 16 * (1 - t)) : Offset((_isLeft ? -12 : 12) * (1 - t), 0);
        return IgnorePointer(
          ignoring: !_cardOpen,
          child: Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: offset,
              child: compact ? child : Transform.scale(scale: 0.97 + 0.03 * t, child: child),
            ),
          ),
        );
      },
      child: card,
    );

    // Telefonda kart ekranın altında, kenarlardan 12 px içeride açılır.
    if (compact) {
      return Positioned(
        left: safe.left + 12,
        right: safe.right + 12 - overhang.right,
        bottom: bottom,
        child: animated,
      );
    }
    // Geniş ekranda sekmenin yanında, dikeyde ortada.
    final cardGap = sideInset + tabWidth + 16;
    final width = math.min(380.0, size.width - cardGap - 24) + overhang.right;
    return Positioned(
      top: top,
      bottom: bottom,
      left: _isLeft ? cardGap : null,
      right: _isLeft ? null : cardGap - overhang.right,
      child: Align(
        alignment: _isLeft ? Alignment.centerLeft : Alignment.centerRight,
        child: SizedBox(width: math.max(0, width), child: animated),
      ),
    );
  }

  Widget _step(BubbleTabColors colors) {
    var list = _visibleSteps();
    if (list.isEmpty) list = _steps;
    // Önceki bir cevap değişip mevcut soru gizlendiyse ilk görünen soruya dönülür.
    final index = math.max(list.indexWhere((question) => question.id == _currentId), 0);
    final question = list[index];
    final isLast = index == list.length - 1;
    final value = _answers[question.id];
    final canContinue = !_submitting && (!question.isRequired || hasAnswer(value));
    final description = _option('description');
    final controller = _texts.putIfAbsent(
      question.id,
      () => TextEditingController(text: value is String ? value : ''),
    );

    final content = <Widget>[
      if (list.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '${index + 1} / ${list.length}',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.48, color: colors.muted),
          ),
        ),
      Text(question.question, style: TextStyle(fontSize: 22, height: 1.25, fontWeight: FontWeight.w700, color: colors.text)),
      if (description.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(description, style: TextStyle(fontSize: 15, height: 1.45, color: colors.muted)),
        ),
      const SizedBox(height: 18),
      BubbleTabField(
        key: ValueKey(question.id),
        question: question,
        value: value,
        colors: colors,
        textController: controller,
        placeholder: _option('placeholder'),
        onChanged: (next) => _setAnswer(question.id, next),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_error!, style: const TextStyle(fontSize: 13, color: Color(0xFFD93025))),
        ),
    ];

    final actions = Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Row(
        children: [
          if (index > 0) ...[
            _BackButton(colors: colors, onTap: _submitting ? null : () => _goTo(list[index - 1].id)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: _PrimaryButton(
              colors: colors,
              label: _submitting ? 'Gönderiliyor…' : isLast ? 'Gönder' : 'Devam',
              onTap: canContinue
                  ? () {
                      if (!isLast) {
                        final next = _visibleSteps();
                        if (index + 1 < next.length) return _goTo(next[index + 1].id);
                      }
                      _submit();
                    }
                  : null,
            ),
          ),
        ],
      ),
    );

    return _CardBody(content: content, actions: actions);
  }

  Widget _thanks(BubbleTabColors colors, bool reduceMotion) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 22, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: _popCurve,
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.rotate(
                angle: -140 * math.pi / 180 * (1 - t),
                child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
              ),
            ),
            child: OnayliyorumMark(color: colors.thanksMark, size: 76),
          ),
          const SizedBox(height: 14),
          Text(
            _survey.successTitle?.trim().isNotEmpty == true ? _survey.successTitle! : 'Teşekkürler!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, height: 1.25, fontWeight: FontWeight.w700, color: colors.text),
          ),
          const SizedBox(height: 10),
          Text(
            _survey.successMessage?.trim().isNotEmpty == true ? _survey.successMessage! : 'Geri bildiriminiz bize ulaştı.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.45, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// Kenar sekmesi: ekran kenarına yapışık, iç köşeleri yuvarlak.
class _Tab extends StatelessWidget {
  const _Tab({
    required this.colors,
    required this.width,
    required this.height,
    required this.left,
    required this.label,
    required this.onTap,
  });

  final BubbleTabColors colors;
  final double width;
  final double height;
  final bool left;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const radius = Radius.circular(12);
    final shape = left
        ? const BorderRadius.only(topRight: radius, bottomRight: radius)
        : const BorderRadius.only(topLeft: radius, bottomLeft: radius);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.tabBackground,
            borderRadius: shape,
            boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 20, offset: Offset(0, 6))],
          ),
          child: OnayliyorumMark(color: colors.tabForeground, size: width >= 56 ? 30 : 26),
        ),
      ),
    );
  }
}

/// Sekmenin yanındaki soru balonu; sekmeyi gösteren küçük bir okla.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.colors, required this.text, required this.left, required this.reduceMotion, required this.onTap});

  final BubbleTabColors colors;
  final String text;
  final bool left;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final arrow = Transform.rotate(
      angle: math.pi / 4,
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: colors.cardBackground,
          border: left
              ? Border(left: BorderSide(color: colors.border), bottom: BorderSide(color: colors.border))
              : Border(top: BorderSide(color: colors.border), right: BorderSide(color: colors.border)),
        ),
      ),
    );
    final bubble = Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              decoration: BoxDecoration(
                color: colors.cardBackground,
                border: Border.all(color: colors.border),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 24, offset: Offset(0, 8))],
              ),
              child: Text(
                text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w600, color: colors.text),
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              left: left ? -6 : null,
              right: left ? null : -6,
              child: Center(child: arrow),
            ),
          ],
        ),
      ),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: _popCurve,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
      ),
      child: bubble,
    );
  }
}

/// Kart çerçevesi; kapat düğmesi sağ üst köşeye taşar. Taşan kısım da dokunulabilsin diye
/// çerçevenin içinde [overhang] kadar boşluk bırakılır.
class _Card extends StatelessWidget {
  const _Card({
    required this.colors,
    required this.maxHeight,
    required this.overhang,
    required this.padding,
    required this.onClose,
    required this.child,
  });

  final BubbleTabColors colors;
  final double maxHeight;
  final EdgeInsets overhang;
  final EdgeInsets padding;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: overhang,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: const [BoxShadow(color: Color(0x29000000), blurRadius: 48, offset: Offset(0, 18))],
              ),
              child: Material(
                color: colors.cardBackground,
                shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: colors.border)),
                clipBehavior: Clip.antiAlias,
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Semantics(
            button: true,
            label: 'Kapat',
            child: GestureDetector(
              onTap: onClose,
              child: Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.cardBackground,
                  border: Border.all(color: colors.border),
                  boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4))],
                ),
                child: BubbleTabCloseIcon(color: colors.text),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Kartın içeriği: soru kısmı kayar, düğmeler altta sabit kalır. Kart çok alçaksa (ör. yatay ekran + klavye)
/// düğmeler de kayan kısma alınır.
class _CardBody extends StatelessWidget {
  const _CardBody({required this.content, required this.actions});

  final List<Widget> content;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final pinActions = constraints.maxHeight >= 240;
      final scroll = SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [...content, if (!pinActions) actions],
        ),
      );
      if (!pinActions) return scroll;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Flexible(child: scroll), actions],
      );
    });
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.colors, required this.label, required this.onTap});

  final BubbleTabColors colors;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          opacity: onTap == null ? 0.55 : 1,
          duration: const Duration(milliseconds: 150),
          child: Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(14)),
            child: Text(label, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: colors.accentText)),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.colors, required this.onTap});

  final BubbleTabColors colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: colors.border, width: 1.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text('Geri', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: colors.text)),
        ),
      ),
    );
  }
}
