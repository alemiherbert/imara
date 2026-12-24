/// The shared pieces every screen is built from. Each one picks the platform's own form:
/// Material 3 on Android, iOS on iPhone. Screens never branch on the platform themselves.
library;

import 'dart:io' show File;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/money.dart';
import 'theme.dart';

// ── Icons ────────────────────────────────────────────────────────────────

/// One name, the platform's own glyph: SF-style on iPhone, Material outlined on Android.
enum Ic {
  home(Icons.home_outlined, CupertinoIcons.house, Icons.home, CupertinoIcons.house_fill),
  people(Icons.group_outlined, CupertinoIcons.person_2, Icons.group, CupertinoIcons.person_2_fill),
  loans(Icons.payments_outlined, CupertinoIcons.arrow_right_arrow_left_circle, Icons.payments, CupertinoIcons.arrow_right_arrow_left_circle_fill),
  meetings(Icons.event_note_outlined, CupertinoIcons.calendar, Icons.event_note, CupertinoIcons.calendar),
  settings(Icons.tune, CupertinoIcons.slider_horizontal_3),
  back(Icons.arrow_back, CupertinoIcons.back),
  close(Icons.close, CupertinoIcons.xmark),
  add(Icons.add, CupertinoIcons.add),
  check(Icons.check, CupertinoIcons.checkmark_alt),
  chevron(Icons.chevron_right, CupertinoIcons.chevron_forward),
  lock(Icons.lock_outline, CupertinoIcons.lock, Icons.lock, CupertinoIcons.lock_fill),
  key(Icons.key_outlined, CupertinoIcons.lock_open),
  warn(Icons.error_outline, CupertinoIcons.exclamationmark_circle),
  search(Icons.search, CupertinoIcons.search),
  share(Icons.share_outlined, CupertinoIcons.share),
  heart(Icons.favorite_outline, CupertinoIcons.heart),
  gavel(Icons.gavel_outlined, CupertinoIcons.hammer),
  coins(Icons.savings_outlined, CupertinoIcons.circle_grid_3x3),
  pie(Icons.pie_chart_outline, CupertinoIcons.chart_pie),
  sms(Icons.sms_outlined, CupertinoIcons.chat_bubble_text),
  edit(Icons.edit_outlined, CupertinoIcons.pencil),
  more(Icons.more_vert, CupertinoIcons.ellipsis),
  phone(Icons.call_outlined, CupertinoIcons.phone),
  minus(Icons.remove, CupertinoIcons.minus),
  clock(Icons.schedule, CupertinoIcons.clock),
  away(Icons.close, CupertinoIcons.xmark),
  person(Icons.person_outline, CupertinoIcons.person),
  calendar(Icons.calendar_today_outlined, CupertinoIcons.calendar_today),
  trash(Icons.delete_outline, CupertinoIcons.delete),
  print(Icons.print_outlined, CupertinoIcons.printer),
  shield(Icons.admin_panel_settings_outlined, CupertinoIcons.person_crop_circle_badge_checkmark),
  history(Icons.receipt_long_outlined, CupertinoIcons.doc_text),
  palette(Icons.palette_outlined, CupertinoIcons.paintbrush),
  camera(Icons.photo_camera_outlined, CupertinoIcons.camera),
  idCard(Icons.badge_outlined, CupertinoIcons.creditcard),
  verified(Icons.verified_outlined, CupertinoIcons.checkmark_seal, Icons.verified, CupertinoIcons.checkmark_seal_fill),
  eye(Icons.visibility_outlined, CupertinoIcons.eye),
  swap(Icons.swap_horiz, CupertinoIcons.arrow_2_squarepath),
  image(Icons.image_outlined, CupertinoIcons.photo),
  vote(Icons.how_to_vote_outlined, CupertinoIcons.hand_raised),
  approval(Icons.task_alt, CupertinoIcons.checkmark_shield, Icons.task_alt, CupertinoIcons.checkmark_shield_fill),
  menu(Icons.menu, CupertinoIcons.line_horizontal_3);

  const Ic(this.android, this.ios, [this.androidOn, this.iosOn]);
  final IconData android, ios;
  final IconData? androidOn, iosOn;

  IconData of(BuildContext context, {bool on = false}) => context.ios ? (on ? iosOn ?? ios : ios) : (on ? androidOn ?? android : android);
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, this.color, this.on = false});
  final Ic icon;
  final double? size;
  final Color? color;
  final bool on;
  @override
  Widget build(BuildContext context) => Icon(
    icon.of(context, on: on),
    size: size ?? (context.ios ? 22 : 24),
    color: color,
  );
}

// ── Pages ────────────────────────────────────────────────────────────────

enum Lead { none, back, close }

/// A screen: a top bar and a scrolling body.
/// Tab roots use iOS's collapsing large title; other pages a standard bar with back or close.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    this.large = false,
    this.lead = Lead.back,
    this.actions = const [],
    required this.slivers,
    this.bottom,
    this.onLead,
    this.background,
    this.closeLabel = 'Cancel',
    this.wideMax = 760,
  });

  /// How wide the page may grow on a computer screen. Tables ask for more.
  final double wideMax;

  final String title;
  final bool large;
  final Lead lead;
  final List<Widget> actions;
  final List<Widget> slivers;

  /// Pinned under the content: the main action of the screen.
  final Widget? bottom;
  final VoidCallback? onLead;
  final Color? background;

  /// The iPhone's word for leaving a modal page: Cancel when it throws work away, Close when it keeps it.
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final leadTap = onLead ?? () => Navigator.of(context).maybePop();
    final lead = this.lead == Lead.back && !Navigator.of(context).canPop() ? Lead.none : this.lead;
    final bg = background ?? c.bg;
    final body = CustomScrollView(
      slivers: [
        if (context.ios && large)
          CupertinoSliverNavigationBar(
            largeTitle: SizedBox(
              width: MediaQuery.sizeOf(context).width - 32,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1)),
            ),
            middle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            alwaysShowMiddle: false,
            backgroundColor: bg.withValues(alpha: .86),
            border: null,
            leading: _iosLead(context, leadTap),
            trailing: _row(actions),
            stretch: true,
          )
        else if (context.ios)
          const SliverToBoxAdapter(child: SizedBox(height: 8))
        else
          SliverAppBar(
            pinned: true,
            toolbarHeight: 64,
            backgroundColor: bg,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            titleSpacing: lead == Lead.none ? 16 : 4,
            leading: lead == Lead.none ? null : IconButton(onPressed: leadTap, icon: AppIcon(lead == Lead.close ? Ic.close : Ic.back), tooltip: lead == Lead.close ? 'Close' : 'Back'),
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(title, style: context.t.largeTitle, maxLines: 1),
            ),
            actions: [...actions, const SizedBox(width: 4)],
          ),
        ...slivers,
        SliverToBoxAdapter(child: SizedBox(height: bottom == null ? 32 : 16)),
      ],
    );
    Widget content = Column(
      children: [
        Expanded(child: body),
        if (bottom != null) _BottomBar(child: bottom!),
      ],
    );
    if (hasSidebar(context)) {
      content = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wideMax),
          child: content,
        ),
      );
    }
    return context.ios
        ? CupertinoPageScaffold(
            backgroundColor: bg,
            navigationBar: large
                ? null
                : CupertinoNavigationBar(
                    middle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    backgroundColor: bg.withValues(alpha: .86),
                    border: null,
                    leading: _iosLead(context, leadTap),
                    trailing: _row(actions),
                  ),
            child: Material(
              type: MaterialType.transparency,
              child: large ? content : SafeArea(bottom: false, child: content),
            ),
          )
        : Scaffold(backgroundColor: bg, body: content);
  }

  Widget? _iosLead(BuildContext context, VoidCallback tap) => switch (lead) {
    Lead.none => null,
    Lead.back => null, // CupertinoNavigationBar adds the back chevron with the previous title.
    Lead.close => CupertinoButton(padding: EdgeInsets.zero, onPressed: tap, child: Text(closeLabel)),
  };

  Widget? _row(List<Widget> a) => a.isEmpty ? null : Row(mainAxisSize: MainAxisSize.min, children: a);
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.c.bg,
      border: context.ios ? Border(top: BorderSide(color: context.c.line, width: .5)) : null,
    ),
    child: SafeArea(
      top: false,
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), child: child),
    ),
  );
}

/// A top-bar action: an icon button on Android, a plain tinted button on iPhone.
class BarAction extends StatelessWidget {
  const BarAction({super.key, this.icon, this.label, required this.onTap, this.tooltip});
  final Ic? icon;
  final String? label;
  final String? tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    if (context.ios) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(44, 44),
        onPressed: onTap,
        child: icon != null
            ? AppIcon(icon!, size: 24, color: context.c.primary)
            : Text(
                label!,
                style: context.t.body.copyWith(color: context.c.primary, fontWeight: FontWeight.w600),
              ),
      );
    }
    return icon != null ? IconButton(onPressed: onTap, icon: AppIcon(icon!), tooltip: tooltip ?? label) : TextButton(onPressed: onTap, child: Text(label!));
  }
}

// ── Lists ────────────────────────────────────────────────────────────────

/// A titled block of rows. Android: Inala's grouped list (rows 2 dp apart, outer corners 20).
/// iPhone: an inset grouped list with hairline separators.
class Section extends StatelessWidget {
  const Section({super.key, this.title, this.trailing, required this.children, this.footer, this.flush = false});
  final String? title;
  final Widget? trailing;
  final List<Widget> children;
  final String? footer;

  /// Content that isn't rows (a chart, a card): no row styling, heading flush with it.
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t, ios = context.ios;
    final heading = title == null
        ? null
        : Padding(
            padding: EdgeInsets.fromLTRB(ios ? 20 : (flush ? 16 : 32), ios ? 0 : 20, ios ? 20 : 32, ios ? 6 : 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(title!, style: t.section, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                if (trailing != null)
                  DefaultTextStyle(
                    style: t.label.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                    child: trailing!,
                  ),
              ],
            ),
          );
    Widget list;
    if (flush) {
      list = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
    } else if (ios) {
      list = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: c.raised,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 72),
                      child: Container(height: .5, color: c.line),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      );
    } else {
      list = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 2),
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(i == 0 ? 20 : 4), bottom: Radius.circular(i == children.length - 1 ? 20 : 4)),
                  child: ColoredBox(color: c.card, child: children[i]),
                ),
              ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(top: ios && title == null ? 20 : (ios ? 24 : 0)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?heading,
          list,
          if (footer != null)
            Padding(
              padding: EdgeInsets.fromLTRB(ios ? 32 : 32, 8, 32, 0),
              child: Text(footer!, style: t.label),
            ),
        ],
      ),
    );
  }
}

/// One row: a leading circle, a title with a line under it, and a figure on the right.
class Tile extends StatelessWidget {
  const Tile({super.key, this.leading, required this.title, this.subtitle, this.subtitleColor, this.trailing, this.trailingSub, this.onTap, this.chevron, this.dense = false});

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;

  /// Usually an amount; it keeps its full width and the title gives way.
  final Widget? trailing;
  final String? trailingSub;
  final VoidCallback? onTap;

  /// Shown on iPhone when the row opens something; null means "when tappable".
  final bool? chevron;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t, ios = context.ios;
    final showChevron = ios && (chevron ?? onTap != null);
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: dense ? 52 : (ios ? 60 : 64)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, dense ? 8 : 12, showChevron ? 8 : 16, dense ? 8 : 12),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 16)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: t.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: t.support.copyWith(color: subtitleColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DefaultTextStyle(style: t.amount, child: trailing!),
                  if (trailingSub != null) Text(trailingSub!, style: t.support, maxLines: 1),
                ],
              ),
            ],
            if (showChevron) ...[const SizedBox(width: 6), Icon(CupertinoIcons.chevron_forward, size: 16, color: c.outline.withValues(alpha: .7))],
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return ios ? _IosPress(onTap: onTap!, child: row) : InkWell(onTap: onTap, child: row);
  }
}

/// iOS rows darken while held instead of rippling.
class _IosPress extends StatefulWidget {
  const _IosPress({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;
  @override
  State<_IosPress> createState() => _IosPressState();
}

class _IosPressState extends State<_IosPress> {
  bool down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => down = true),
    onTapCancel: () => setState(() => down = false),
    onTapUp: (_) => setState(() => down = false),
    onTap: widget.onTap,
    child: ColoredBox(color: down ? context.c.line.withValues(alpha: .6) : Colors.transparent, child: widget.child),
  );
}

/// The 40 dp circle at the start of a row: a person's initials or an icon.
class Badge40 extends StatelessWidget {
  const Badge40({super.key, this.text, this.icon, this.background, this.foreground, this.size = 40});
  final String? text;
  final Ic? icon;
  final Color? background, foreground;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = foreground ?? c.onMint;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background ?? c.mint, shape: BoxShape.circle),
      child: icon != null
          ? AppIcon(icon!, size: size * .55, color: fg)
          : Text(
              text ?? '',
              style: context.t.label.copyWith(color: fg, fontSize: size * .36, fontWeight: FontWeight.w600, height: 1),
            ),
    );
  }
}

/// A photo kept by reference: a file on the phone, a URL on the web. Practice-group photos have no file
/// and draw [placeholder].
class RefImage extends StatelessWidget {
  const RefImage(this.ref, {super.key, required this.placeholder, this.fit = BoxFit.cover});
  final String ref;
  final Widget placeholder;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    if (ref.startsWith('demo:')) return placeholder;
    final img = kIsWeb || ref.startsWith('http') ? Image.network(ref, fit: fit) : Image.file(File(ref), fit: fit);
    return img;
  }
}

/// A member's face: their photo, or their initials.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.initials, this.photo, this.size = 40});
  final String initials;
  final String? photo;
  final double size;
  @override
  Widget build(BuildContext context) {
    final badge = Badge40(text: initials, size: size);
    if (photo == null) return badge;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: RefImage(
          photo!,
          placeholder: _DemoFace(initials: initials, size: size),
        ),
      ),
    );
  }
}

/// Stands in for a photo in the practice group: a soft portrait shape behind the initials.
class _DemoFace extends StatelessWidget {
  const _DemoFace({required this.initials, required this.size});
  final String initials;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      color: c.heroSoft,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: -size * .32,
            child: Container(
              width: size * .86,
              height: size * .66,
              decoration: BoxDecoration(color: c.hero.withValues(alpha: .28), shape: BoxShape.circle),
            ),
          ),
          Positioned(
            top: size * .16,
            child: Container(
              width: size * .42,
              height: size * .42,
              decoration: BoxDecoration(color: c.hero.withValues(alpha: .28), shape: BoxShape.circle),
            ),
          ),
          Text(
            initials,
            style: context.t.label.copyWith(color: c.onMint, fontSize: size * .3, fontWeight: FontWeight.w700, height: 1),
          ),
        ],
      ),
    );
  }
}

// ── Cards and figures ────────────────────────────────────────────────────

/// The first card on a screen: a label and a big number, with optional figures under it.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.label, required this.value, this.hero = false, this.children = const [], this.trailing});
  final String label;
  final String value;
  final bool hero;
  final List<Widget> children;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    final fg = hero ? c.onHero : c.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: hero ? c.hero : (context.ios ? c.raised : c.card), borderRadius: BorderRadius.circular(context.ios ? 20 : 28)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: t.label.copyWith(
                      color: fg.withValues(alpha: hero ? .82 : 1),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 4),
            FitText(value, style: t.big.copyWith(color: fg)),
            if (children.isNotEmpty) ...[const SizedBox(height: 16), ...children],
          ],
        ),
      ),
    );
  }
}

/// Two figures side by side under a summary number.
class Figures extends StatelessWidget {
  const Figures({super.key, required this.items, this.onHero = false});
  final List<(String, String)> items;
  final bool onHero;
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    final fg = onHero ? c.onHero : c.text;
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) Container(width: 1, height: 36, margin: const EdgeInsets.symmetric(horizontal: 16), color: fg.withValues(alpha: .18)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  items[i].$1,
                  style: t.label.copyWith(color: fg.withValues(alpha: onHero ? .78 : 1)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                FitText(items[i].$2, style: t.amount.copyWith(color: fg)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// One line of text that shrinks to fit rather than wrap or be cut (amounts, titles).
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, required this.style, this.align = Alignment.centerLeft});
  final String text;
  final TextStyle style;
  final Alignment align;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: align,
    child: Text(text, style: style, maxLines: 1, softWrap: false),
  );
}

/// An amount in a row: the full figure when it fits, the short form (1.2M) when it doesn't.
class Amount extends StatelessWidget {
  const Amount(this.value, {super.key, this.style, this.sign});
  final int value;
  final TextStyle? style;
  final String? sign;
  @override
  Widget build(BuildContext context) {
    final s = style ?? DefaultTextStyle.of(context).style;
    final full = (sign ?? '') + money(value);
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedWidth) return Text(full, style: s, maxLines: 1, semanticsLabel: full);
        final tp = TextPainter(
          text: TextSpan(text: full, style: s),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final text = tp.width <= box.maxWidth ? full : (sign ?? '') + moneyShort(value);
        return Text(text, style: s, maxLines: 1, semanticsLabel: full);
      },
    );
  }
}

/// 8 dp bar on a mint track.
class Bar extends StatelessWidget {
  const Bar({super.key, required this.value, this.color, this.track, this.height = 8});
  final double value;
  final Color? color, track;
  final double height;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track ?? c.mint)),
            FractionallySizedBox(
              widthFactor: value.clamp(0, 1).toDouble(),
              heightFactor: 1,
              alignment: AlignmentDirectional.centerStart,
              child: ColoredBox(color: color ?? c.primary),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Buttons ──────────────────────────────────────────────────────────────

/// The main action at the bottom of a screen or sheet.
class MainButton extends StatelessWidget {
  const MainButton(this.label, {super.key, required this.onTap, this.icon, this.danger = false, this.tone = false});
  final String label;
  final VoidCallback? onTap;
  final Ic? icon;
  final bool danger;

  /// A quieter, mint version.
  final bool tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bg = danger ? c.danger : (tone ? c.mint : c.primary);
    final fg = danger ? c.onPrimary : (tone ? c.onMint : c.onPrimary);
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[AppIcon(icon!, size: 20, color: onTap == null ? null : fg), const SizedBox(width: 8)],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
    if (context.ios) {
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          color: bg,
          disabledColor: c.line,
          borderRadius: BorderRadius.circular(14),
          onPressed: onTap,
          child: DefaultTextStyle(
            style: context.t.headline.copyWith(color: onTap == null ? c.outline : fg),
            child: IconTheme(
              data: IconThemeData(color: fg),
              child: child,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          shape: const StadiumBorder(),
          textStyle: context.t.headline.copyWith(fontSize: 14, height: 20 / 14),
        ),
        child: child,
      ),
    );
  }
}

/// A small button inside a card or row.
class SmallButton extends StatelessWidget {
  const SmallButton(this.label, {super.key, required this.onTap, this.filled = false, this.onHero = false});
  final String label;
  final VoidCallback? onTap;
  final bool filled, onHero;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bg = onHero ? c.onHero : (filled ? c.primary : c.mint);
    final fg = onHero ? c.hero : (filled ? c.onPrimary : c.onMint);
    if (context.ios) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        minimumSize: const Size(0, 36),
        color: bg,
        borderRadius: BorderRadius.circular(18),
        onPressed: onTap,
        child: Text(
          label,
          style: context.t.support.copyWith(color: fg, fontWeight: FontWeight.w600),
        ),
      );
    }
    return SizedBox(
      height: 40,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: context.t.label.copyWith(fontSize: 14, height: 20 / 14),
        ),
        child: Text(label),
      ),
    );
  }
}

/// Two to four fixed choices. Android: a connected button group; iPhone: a segmented control.
class Choice<T extends Object> extends StatelessWidget {
  const Choice({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    if (context.ios) {
      return SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<T>(
          groupValue: value,
          backgroundColor: c.card,
          thumbColor: c.raised,
          onValueChanged: (v) => v == null ? null : onChanged(v),
          children: {
            for (final (v, l) in options)
              v: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  l,
                  style: t.support.copyWith(color: c.text, fontWeight: FontWeight.w500),
                ),
              ),
          },
        ),
      );
    }
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            child: Material(
              color: options[i].$1 == value ? c.primary : c.card,
              shape: options[i].$1 == value
                  ? const StadiumBorder()
                  : RoundedRectangleBorder(
                      borderRadius: BorderRadius.horizontal(left: Radius.circular(i == 0 ? 20 : 8), right: Radius.circular(i == options.length - 1 ? 20 : 8)),
                    ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onChanged(options[i].$1),
                child: SizedBox(
                  height: 40,
                  child: Center(
                    child: Text(
                      options[i].$2,
                      style: t.label.copyWith(fontSize: 14, height: 20 / 14, color: options[i].$1 == value ? c.onPrimary : c.text),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// An on/off switch in the platform's own form.
class Toggle extends StatelessWidget {
  const Toggle({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => context.ios ? CupertinoSwitch(value: value, onChanged: onChanged, activeTrackColor: context.c.primary) : Switch(value: value, onChanged: onChanged);
}

// ── Sheets and dialogs ───────────────────────────────────────────────────

/// A sheet over the current screen: Material's bottom sheet, or an iOS page sheet.
Future<T?> showSheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder, String? done, bool full = false}) {
  if (context.ios) {
    return Navigator.of(context).push<T>(
      CupertinoSheetRoute<T>(
        scrollableBuilder: (ctx, controller) => _IosSheet(title: title, child: builder(ctx)),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: context.c.bg,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(title, style: ctx.t.title),
          ),
          Flexible(child: SingleChildScrollView(child: builder(ctx))),
        ],
      ),
    ),
  );
}

class _IosSheet extends StatelessWidget {
  const _IosSheet({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    backgroundColor: context.c.bg,
    navigationBar: CupertinoNavigationBar(
      middle: Text(title),
      backgroundColor: context.c.bg,
      border: null,
      automaticallyImplyLeading: false,
      leading: CupertinoButton(padding: EdgeInsets.zero, onPressed: () => Navigator.of(context).maybePop(), child: const Text('Cancel')),
    ),
    child: SafeArea(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: child),
          ),
        ),
      ),
    ),
  );
}

/// Asks before something that can't be undone.
Future<bool> confirm(BuildContext context, {required String title, String? body, required String action, bool danger = false}) async {
  final r = await showAdaptiveDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog.adaptive(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        _dialogAction(ctx, 'Cancel', () => Navigator.pop(ctx, false)),
        _dialogAction(ctx, action, () => Navigator.pop(ctx, true), danger: danger, main: true),
      ],
    ),
  );
  return r ?? false;
}

Widget _dialogAction(BuildContext context, String label, VoidCallback onTap, {bool danger = false, bool main = false}) => context.ios
    ? CupertinoDialogAction(onPressed: onTap, isDestructiveAction: danger, isDefaultAction: main && !danger, child: Text(label))
    : TextButton(
        onPressed: onTap,
        child: Text(label, style: danger ? TextStyle(color: context.c.danger) : null),
      );

/// A short note at the foot of the screen: "Sent for agreement", "Meeting 16 saved".
void tell(BuildContext context, String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

/// A light tap of feedback on a choice, as both platforms do for pickers and steppers.
void tick() => HapticFeedback.selectionClick();

// ── Computer screens ─────────────────────────────────────────────────────

/// A computer or tablet held sideways: the app shows a sidebar and wide tables instead of tabs and rows.
bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 1000;

/// A tablet, held either way, or a computer: the app shows a sidebar instead of tabs.
bool hasSidebar(BuildContext context) => MediaQuery.sizeOf(context).width >= 720;

/// A column of a [WideTable]: its heading, its share of the width, and whether it holds figures.
typedef Col = ({String label, int flex, bool end});

Col col(String label, {int flex = 2, bool end = false}) => (label: label, flex: flex, end: end);

/// A plain table for a computer screen: a heading row and rows that can be opened.
class WideTable extends StatelessWidget {
  const WideTable({super.key, required this.columns, required this.rows, this.onTap});
  final List<Col> columns;
  final List<List<Widget>> rows;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    Widget line(List<Widget> cells, {bool head = false}) => Padding(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: head ? 12 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final (i, cell) in cells.indexed) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(
              flex: columns[i].flex,
              child: Align(
                alignment: columns[i].end ? Alignment.centerRight : Alignment.centerLeft,
                child: DefaultTextStyle(
                  style: (head ? t.label : t.body).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  child: cell,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.ios ? 12 : 20),
        child: ColoredBox(
          color: context.ios ? c.raised : c.card,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              line([for (final k in columns) Text(k.label)], head: true),
              for (final (i, r) in rows.indexed) ...[
                Container(height: 1, color: c.line),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: onTap == null ? null : () => onTap!(i), child: line(r)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
