/// Entry pieces: text and amount fields, the sheets that ask for an amount or a member,
/// the share stamps and the step bar of a meeting.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/money.dart';
import '../domain/model.dart';
import 'kit.dart';
import 'theme.dart';

/// A labelled text field: outlined on Android, a filled rounded field on iPhone.
class Field extends StatelessWidget {
  const Field({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboard,
    this.formatters,
    this.autofocus = false,
    this.maxLength,
    this.onChanged,
    this.capitalize = TextCapitalization.sentences,
  });

  final String label;
  final String? hint;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final bool autofocus;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final TextCapitalization capitalize;

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    final fmt = [if (maxLength != null) LengthLimitingTextInputFormatter(maxLength), ...?formatters];
    if (context.ios) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text(label, style: t.label),
          ),
          CupertinoTextField(
            controller: controller,
            placeholder: hint,
            keyboardType: keyboard,
            inputFormatters: fmt,
            autofocus: autofocus,
            onChanged: onChanged,
            textCapitalization: capitalize,
            style: t.body,
            placeholderStyle: t.body.copyWith(color: c.outline),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(12)),
            cursorColor: c.primary,
          ),
        ],
      );
    }
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      inputFormatters: fmt,
      autofocus: autofocus,
      onChanged: onChanged,
      textCapitalization: capitalize,
      style: t.body,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }
}

/// A large amount being typed, with the currency before it.
class AmountField extends StatelessWidget {
  const AmountField({super.key, required this.controller, required this.currency, this.autofocus = true, this.onChanged});
  final TextEditingController controller;
  final Currency currency;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    final style = t.big.copyWith(fontSize: context.ios ? 40 : 36, height: 1.15);
    final fmt = [AmountInputFormatter(decimals: currency.decimals)];
    final kb = TextInputType.numberWithOptions(decimal: currency.decimals > 0);
    final field = context.ios
        ? CupertinoTextField(
            controller: controller,
            autofocus: autofocus,
            keyboardType: kb,
            inputFormatters: fmt,
            onChanged: onChanged,
            style: style,
            placeholder: '0',
            placeholderStyle: style.copyWith(color: c.line),
            decoration: null,
            padding: EdgeInsets.zero,
            cursorColor: c.primary,
            enableInteractiveSelection: false,
          )
        : TextField(
            controller: controller,
            autofocus: autofocus,
            keyboardType: kb,
            inputFormatters: fmt,
            onChanged: onChanged,
            style: style,
            cursorColor: c.primary,
            enableInteractiveSelection: false,
            decoration: InputDecoration(
              border: InputBorder.none,
              isCollapsed: true,
              hintText: '0',
              hintStyle: style.copyWith(color: c.line),
            ),
          );
    return Row(
      crossAxisAlignment: context.ios ? CrossAxisAlignment.center : CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(currency.code, style: t.headline.copyWith(color: c.outline)),
        const SizedBox(width: 10),
        Expanded(child: field),
      ],
    );
  }
}

/// Asks for an amount in a sheet. Quick amounts sit under the field as chips.
Future<int?> askAmount(
  BuildContext context, {
  required String title,
  required Currency currency,
  int? initial,
  int? max,
  String? note,
  List<(String, int)> quick = const [],
  String action = 'Done',
  bool allowZero = true,
}) => showSheet<int>(
  context,
  title: title,
  builder: (ctx) => _AmountSheet(currency: currency, initial: initial, max: max, note: note, quick: quick, action: action, allowZero: allowZero),
);

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({required this.currency, this.initial, this.max, this.note, required this.quick, required this.action, required this.allowZero});
  final Currency currency;
  final int? initial, max;
  final String? note;
  final List<(String, int)> quick;
  final String action;
  final bool allowZero;
  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final ctl = TextEditingController(text: widget.initial == null || widget.initial == 0 ? '' : amountToType(widget.initial!, decimals: widget.currency.decimals));
  int? get value => typedAmount(ctl.text, decimals: widget.currency.decimals);

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    final v = value ?? 0;
    final over = widget.max != null && v > widget.max!;
    final ok = !over && (widget.allowZero || v > 0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AmountField(controller: ctl, currency: widget.currency, onChanged: (_) => setState(() {})),
          const SizedBox(height: 6),
          Text(
            over ? 'More than ${money(widget.max!, decimals: widget.currency.decimals)}' : widget.note ?? '',
            style: t.support.copyWith(color: over ? c.danger : null),
          ),
          if (widget.quick.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, amount) in widget.quick)
                  _Chip(
                    label: label,
                    selected: v == amount,
                    onTap: () {
                      tick();
                      setState(() => ctl.text = amountToType(amount, decimals: widget.currency.decimals));
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          MainButton(widget.action, onTap: ok ? () => Navigator.pop(context, v) : null),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    return Material(
      color: selected ? c.mint : Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: selected ? c.mint : c.line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: t.support.copyWith(color: selected ? c.onMint : c.text, fontWeight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}

/// A row of chips to pick one of; used for reasons and terms.
class ChipRow<T> extends StatelessWidget {
  const ChipRow({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T? value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [for (final (v, l) in options) _Chip(label: l, selected: v == value, onTap: () => onChanged(v))],
  );
}

/// Picks one member from a list in a sheet. Members that can't be picked are greyed with the reason.
Future<Member?> pickMember(BuildContext context, {required String title, required List<Member> members, String? Function(Member)? subtitle, String? Function(Member)? blocked}) => showSheet<Member>(
  context,
  title: title,
  builder: (ctx) {
    final c = ctx.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Section(
        children: [
          for (final m in members)
            () {
              final why = blocked?.call(m);
              return Opacity(
                opacity: why == null ? 1 : .45,
                child: Tile(
                  leading: Badge40(text: m.initials),
                  title: m.name,
                  subtitle: why ?? subtitle?.call(m),
                  subtitleColor: why == null ? null : c.muted,
                  chevron: false,
                  onTap: why == null ? () => Navigator.pop(ctx, m) : null,
                ),
              );
            }(),
        ],
      ),
    );
  },
);

/// Shares bought this meeting, as stamps in a passbook: tap the third circle for three shares.
class ShareStamps extends StatelessWidget {
  const ShareStamps({super.key, required this.value, required this.max, required this.onChanged, this.size = 30});
  final int value, max;
  final ValueChanged<int> onChanged;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= max; i++)
          Semantics(
            button: true,
            selected: i <= value,
            label: '$i ${i == 1 ? 'share' : 'shares'}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                tick();
                onChanged(i == value ? i - 1 : i);
              },
              child: Padding(
                padding: EdgeInsets.only(left: i == 1 ? 0 : 6, top: 7, bottom: 7),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= value ? c.primary : Colors.transparent,
                    border: Border.all(color: i <= value ? c.primary : c.outline.withValues(alpha: .45), width: 1.5),
                  ),
                  child: i <= value ? Icon(context.ios ? CupertinoIcons.checkmark_alt : Icons.check, size: size * .58, color: c.onPrimary) : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Where a meeting is: one segment per step, filled up to the current one.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.count, required this.index});
  final int count, index;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 4,
              decoration: BoxDecoration(color: i <= index ? c.primary : c.line, borderRadius: BorderRadius.circular(2)),
            ),
          ),
        ],
      ],
    );
  }
}

enum Tone { neutral, good, warn, bad }

/// A small rounded label: "Loan meeting", "Overdue", "Late".
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.tone = Tone.neutral});
  final String text;
  final Tone tone;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = switch (tone) {
      Tone.neutral => (c.card, c.muted),
      Tone.good => (c.mint, c.onMint),
      Tone.warn => (c.brass, c.onBrass),
      Tone.bad => (c.dangerSoft, c.onDangerSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(
        text,
        style: context.t.label.copyWith(color: fg, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Padding for content blocks that aren't rows.
class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(height: size);
}

SliverToBoxAdapter box(Widget child) => SliverToBoxAdapter(child: child);

/// Loan lengths: a few common ones as chips, and Other for any number of weeks or months.
class TermPicker extends StatelessWidget {
  const TermPicker({super.key, required this.value, required this.onChanged, this.presets = const [Term(4), Term(8), Term(12), Term(6, TermUnit.months)]});
  final Term value;
  final ValueChanged<Term> onChanged;
  final List<Term> presets;
  @override
  Widget build(BuildContext context) {
    final custom = !presets.contains(value);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in presets) _Chip(label: p.label, selected: p == value, onTap: () => onChanged(p)),
        _Chip(
          label: custom ? value.label : 'Other',
          selected: custom,
          onTap: () async {
            final t = await askTerm(context, initial: value);
            if (t != null) onChanged(t);
          },
        ),
      ],
    );
  }
}

/// Any loan length: a number and weeks or months.
Future<Term?> askTerm(BuildContext context, {required Term initial, String title = 'How long?'}) => showSheet<Term>(
  context,
  title: title,
  builder: (_) => _TermSheet(initial: initial),
);

class _TermSheet extends StatefulWidget {
  const _TermSheet({required this.initial});
  final Term initial;
  @override
  State<_TermSheet> createState() => _TermSheetState();
}

class _TermSheetState extends State<_TermSheet> {
  late final ctl = TextEditingController(text: '${widget.initial.count}');
  late TermUnit unit = widget.initial.unit;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(ctl.text) ?? 0;
    final ok = n > 0 && n <= (unit == TermUnit.weeks ? 260 : 60);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Field(
            label: 'Number',
            controller: ctl,
            autofocus: true,
            keyboard: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 3,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          Choice<TermUnit>(options: const [(TermUnit.weeks, 'Weeks'), (TermUnit.months, 'Months')], value: unit, onChanged: (u) => setState(() => unit = u)),
          const SizedBox(height: 24),
          MainButton(ok ? 'Use ${Term(n, unit).label}' : 'Use', onTap: ok ? () => Navigator.pop(context, Term(n, unit)) : null),
        ],
      ),
    );
  }
}
