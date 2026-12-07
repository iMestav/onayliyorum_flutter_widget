import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'bubble_tab_style.dart';
import 'models.dart';

// Soru balonu kartındaki cevap alanları; ölçüler web widget'ındaki theme/bubbleTab.ts ile aynı.

const _numericTypes = {'RATING', 'NPS', 'CSAT', 'CES'};

/// Seçilebilir kutucuk: puan, evet / hayır ve seçenekler.
class BubbleTabChip extends StatelessWidget {
  const BubbleTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.colors,
    this.height,
    this.radius = 12,
    this.padding = EdgeInsets.zero,
    this.alignment = Alignment.center,
    this.fontWeight = FontWeight.w600,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final BubbleTabColors colors;
  final double? height;
  final double radius;
  final EdgeInsets padding;
  final Alignment alignment;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: height,
          padding: padding,
          alignment: alignment,
          decoration: BoxDecoration(
            color: selected ? colors.accent : colors.chipBackground,
            border: Border.all(color: selected ? colors.text : colors.border, width: 1.5),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Text(
            label,
            textAlign: alignment == Alignment.center ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              fontSize: 15,
              height: 1.35,
              fontWeight: fontWeight,
              color: selected ? colors.accentText : colors.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// Puan ölçeği: kutucuklar satıra sığdığı kadar yan yana dizilir, satırı eşit genişlikte doldurur
/// (web'deki `flex: 1 0 34px` + `flex-wrap`).
class _Scale extends StatelessWidget {
  const _Scale({required this.question, required this.value, required this.onChanged, required this.colors});

  final OnayliyorumQuestion question;
  final Object? value;
  final ValueChanged<Object?> onChanged;
  final BubbleTabColors colors;

  static const double _minWidth = 34;
  static const double _gap = 6;

  @override
  Widget build(BuildContext context) {
    final min = question.minRate;
    final max = math.max(question.maxRate, min);
    final rates = [for (var rate = min; rate <= max; rate++) rate];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final perRow = math.max(1, ((constraints.maxWidth + _gap) / (_minWidth + _gap)).floor());
            final rows = <List<int>>[
              for (var start = 0; start < rates.length; start += perRow) rates.sublist(start, math.min(start + perRow, rates.length)),
            ];
            return Column(
              children: [
                for (var index = 0; index < rows.length; index++)
                  Padding(
                    padding: EdgeInsets.only(top: index == 0 ? 0 : _gap),
                    child: Row(
                      children: [
                        for (var item = 0; item < rows[index].length; item++) ...[
                          if (item > 0) const SizedBox(width: _gap),
                          Expanded(
                            child: BubbleTabChip(
                              label: '${rows[index][item]}',
                              selected: value == rows[index][item],
                              onTap: () => onChanged(rows[index][item]),
                              colors: colors,
                              height: 42,
                              radius: 10,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        if (question.answerType == 'NPS')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            // Dar ekranda iki uç yazı satıra kırılır, taşmaz.
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text('Hiç olası değil', style: TextStyle(fontSize: 12, color: colors.muted))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Kesinlikle', textAlign: TextAlign.end, style: TextStyle(fontSize: 12, color: colors.muted)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Sorunun cevap alanı. Metin kutusunun denetleyicisi kartta tutulur; Geri ile dönülünce metin kaybolmaz.
class BubbleTabField extends StatelessWidget {
  const BubbleTabField({
    super.key,
    required this.question,
    required this.value,
    required this.onChanged,
    required this.colors,
    required this.textController,
    this.placeholder = '',
  });

  final OnayliyorumQuestion question;
  final Object? value;
  final ValueChanged<Object?> onChanged;
  final BubbleTabColors colors;
  final TextEditingController textController;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    if (question.answerType == 'FREE_TEXT') {
      final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.border, width: 1.5),
      );
      return TextField(
        controller: textController,
        onChanged: onChanged,
        minLines: 4,
        maxLines: 6,
        maxLength: 2000,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        cursorColor: colors.text,
        style: TextStyle(fontSize: 16, height: 1.45, color: colors.text),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: colors.fieldBackground,
          hintText: placeholder.isNotEmpty ? placeholder : 'Görüşünüzü yazın',
          hintStyle: TextStyle(fontSize: 16, height: 1.45, color: colors.muted.withOpacity(0.85)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          counterText: '',
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(borderSide: BorderSide(color: colors.text, width: 1.5)),
        ),
      );
    }

    if (_numericTypes.contains(question.answerType)) {
      return _Scale(question: question, value: value, onChanged: onChanged, colors: colors);
    }

    if (question.answerType == 'YES_NO') {
      return Row(
        children: [
          Expanded(
            child: BubbleTabChip(label: 'Evet', selected: value == true, onTap: () => onChanged(true), colors: colors, height: 46),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BubbleTabChip(label: 'Hayır', selected: value == false, onTap: () => onChanged(false), colors: colors, height: 46),
          ),
        ],
      );
    }

    // SINGLE_CHOICE / MULTIPLE_CHOICE
    final multiple = question.answerType == 'MULTIPLE_CHOICE';
    final selected = multiple && value is List ? (value as List).map((item) => '$item').toList() : <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < question.options.length; index++) ...[
          if (index > 0) const SizedBox(height: 8),
          Builder(builder: (context) {
            final option = question.options[index];
            final isSelected = multiple ? selected.contains(option.value) : value == option.value;
            return BubbleTabChip(
              label: option.label,
              selected: isSelected,
              colors: colors,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              alignment: Alignment.centerLeft,
              fontWeight: FontWeight.w500,
              onTap: () {
                if (!multiple) return onChanged(option.value);
                onChanged(isSelected
                    ? selected.where((item) => item != option.value).toList()
                    : [...selected, option.value]);
              },
            );
          }),
        ],
      ],
    );
  }
}
