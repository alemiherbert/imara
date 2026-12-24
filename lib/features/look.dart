import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/money.dart';
import '../data/store.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import 'approvals.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// Colours a group can pick. The first is Imara's own green.
const brandColours = [
  (null, 'Imara green'),
  (0xFF0F6E7A, 'Teal'),
  (0xFF1F5FA8, 'Blue'),
  (0xFF4B3FA0, 'Indigo'),
  (0xFF7A3E8E, 'Purple'),
  (0xFFA83A5B, 'Rose'),
  (0xFFB45A34, 'Terracotta'),
  (0xFF8A6A1F, 'Gold'),
];

/// The group's look: its name, its colour, a short name for under the app icon, and its logo.
class LookScreen extends ConsumerStatefulWidget {
  const LookScreen({super.key});
  @override
  ConsumerState<LookScreen> createState() => _LookScreenState();
}

class _LookScreenState extends ConsumerState<LookScreen> {
  late final Group g = ref.read(groupProvider)!;
  late final name = TextEditingController(text: g.name);
  late final short = TextEditingController(text: g.brand.shortName ?? _shortFrom(g.name));
  late int? colour = g.brand.colour;
  late String? logo = g.brand.logo;

  static String _shortFrom(String name) => name.split(' ').first;

  @override
  void dispose() {
    name.dispose();
    short.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, imageQuality: 90);
    if (x != null) setState(() => logo = x.path);
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteFor(Theme.of(context).brightness, colour);
    final t = context.t, c = context.c;
    final ok = name.text.trim().isNotEmpty && short.text.trim().isNotEmpty;
    return AppPage(
      title: 'Name, colours and logo',
      slivers: [
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _Preview(palette: p, name: name.text.trim().isEmpty ? g.name : name.text.trim(), short: short.text.trim(), logo: logo, fund: g.rules.currency.format(4870000)),
          ),
        ),
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Column(
              children: [
                Field(label: 'Group name', controller: name, maxLength: Limits.name, capitalize: TextCapitalization.words, onChanged: (_) => setState(() {})),
                const SizedBox(height: 16),
                Field(label: 'Name under the app icon', hint: 'Up to 12 letters', controller: short, maxLength: 12, capitalize: TextCapitalization.words, onChanged: (_) => setState(() {})),
              ],
            ),
          ),
        ),
        box(
          Section(
            title: 'Colour',
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (final (value, label) in brandColours)
                      Semantics(
                        label: label,
                        selected: value == colour,
                        button: true,
                        child: GestureDetector(
                          onTap: () {
                            tick();
                            setState(() => colour = value);
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: paletteFor(Theme.of(context).brightness, value).primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: value == colour ? c.text : Colors.transparent, width: 2.5, strokeAlign: BorderSide.strokeAlignOutside),
                            ),
                            child: value == colour ? Icon(Icons.check, size: 22, color: paletteFor(Theme.of(context).brightness, value).onPrimary) : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Logo',
            children: [
              Tile(
                leading: _Logo(palette: p, logo: logo, name: name.text, size: 40),
                title: logo == null ? 'Add a logo' : 'Change the logo',
                subtitle: logo == null ? 'Until then, the group\u2019s initials' : 'A square picture works best',
                onTap: _pickLogo,
              ),
              if (logo != null) Tile(dense: true, title: 'Use initials instead', onTap: () => setState(() => logo = null)),
            ],
          ),
        ),
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 12, 32, 0),
            child: Text('Every member\u2019s app takes this look. The icon on the phone\u2019s home screen changes when the group has its own app in the store.', style: t.support),
          ),
        ),
      ],
      bottom: MainButton(
        'Save',
        onTap: !ok
            ? null
            : () {
                final done = ref
                    .read(groupProvider.notifier)
                    .setLook(
                      name: name.text.trim(),
                      brand: Brand(colour: colour, shortName: short.text.trim(), logo: logo),
                    );
                afterAsk(context, done);
                Navigator.of(context).maybePop();
              },
      ),
    );
  }
}

String groupInitials(String name) {
  final words = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty && w[0].toUpperCase() != w[0].toLowerCase()).toList();
  return words.take(2).map((w) => w[0].toUpperCase()).join();
}

class _Logo extends StatelessWidget {
  const _Logo({required this.palette, required this.logo, required this.name, required this.size, this.radius});
  final Palette palette;
  final String? logo, name;
  final double size;
  final double? radius;
  @override
  Widget build(BuildContext context) {
    final initials = Container(
      color: palette.hero,
      alignment: Alignment.center,
      child: Text(
        groupInitials(name ?? ''),
        style: context.t.title.copyWith(color: palette.onHero, fontSize: size * .38, fontWeight: FontWeight.w700, height: 1),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? size / 2),
      child: SizedBox.square(
        dimension: size,
        child: logo == null ? initials : RefImage(logo!, placeholder: initials),
      ),
    );
  }
}

/// How it will look: the icon on a home screen, and the top of the Group tab.
class _Preview extends StatelessWidget {
  const _Preview({required this.palette, required this.name, required this.short, required this.logo, required this.fund});
  final Palette palette;
  final String name, short, fund;
  final String? logo;
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: context.ios ? c.raised : c.card, borderRadius: BorderRadius.circular(context.ios ? 20 : 28)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              _Logo(palette: palette, logo: logo, name: name, size: 64, radius: context.ios ? 15 : 20),
              const SizedBox(height: 6),
              SizedBox(
                width: 76,
                child: Text(
                  short.isEmpty ? ' ' : short,
                  style: t.label.copyWith(color: c.text),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: palette.hero, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: t.label.copyWith(color: palette.onHero.withValues(alpha: .85)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  FitText(
                    fund,
                    style: t.title.copyWith(color: palette.onHero, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: palette.heroSoft.withValues(alpha: .35), borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      'Start meeting',
                      style: t.label.copyWith(color: palette.onHero, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The group's logo or initials, for the Group tab and the web sidebar.
class GroupMark extends ConsumerWidget {
  const GroupMark({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    return _Logo(palette: context.c, logo: g.brand.logo, name: g.name, size: size, radius: size * .28);
  }
}
