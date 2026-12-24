import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../domain/access.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import 'approvals.dart';
import '../domain/approval.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// Who can see what: the admin sets it for officers and for members, and gives each person a level.
class AccessScreen extends ConsumerStatefulWidget {
  const AccessScreen({super.key});
  @override
  ConsumerState<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends ConsumerState<AccessScreen> {
  Level level = Level.member;

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(groupProvider)!;
    final admin = ref.watch(isAdminProvider);
    final store = ref.read(groupProvider.notifier);
    final on = g.access.of(level);
    final t = context.t;
    Widget toggle(Perm p) => Tile(
      dense: true,
      title: p.label,
      trailing: Toggle(value: on.contains(p), onChanged: admin ? (v) => afterAsk(context, store.setAccess(level, p, v)) : (_) {}),
    );
    final people = [...g.members]..sort((a, b) => a.level.index != b.level.index ? a.level.index.compareTo(b.level.index) : a.name.compareTo(b.name));
    return AppPage(
      title: 'Who can see what',
      slivers: [
        box(PendingChanges(act: Act.access)),
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Choice<Level>(options: const [(Level.officer, 'Officers'), (Level.member, 'Members')], value: level, onChanged: (l) => setState(() => level = l)),
          ),
        ),
        box(Section(title: 'Can see', children: [for (final p in Perm.values.where((p) => p.isSee)) toggle(p)])),
        box(_Note('Everyone always sees their own savings, shares and loans.')),
        box(Section(title: 'Can do', children: [for (final p in Perm.values.where((p) => !p.isSee)) toggle(p)])),
        box(
          Section(
            title: 'People',
            trailing: Text('${g.members.where((m) => m.level == Level.admin).length} admin', style: t.support),
            children: [
              for (final m in people)
                Tile(
                  dense: true,
                  leading: Avatar(initials: m.initials, photo: m.identity.photo, size: 36),
                  title: m.name,
                  subtitle: m.title,
                  trailing: Text(m.level.label, style: t.body.copyWith(color: m.level == Level.admin ? context.c.primary : context.c.muted)),
                  onTap: admin ? () => _pickLevel(context, g, m) : null,
                ),
            ],
          ),
        ),
        box(_Note('Admins can do everything, and are the only ones who can change this page.')),
      ],
    );
  }

  Future<void> _pickLevel(BuildContext context, Group g, Member m) async {
    final admins = g.members.where((x) => x.level == Level.admin).length;
    final lastAdmin = m.level == Level.admin && admins == 1;
    const about = {Level.admin: 'Can do everything and sets who can see what', Level.officer: 'Sees and does what officers are allowed', Level.member: 'Sees and does what members are allowed'};
    final l = await showSheet<Level>(
      context,
      title: m.name,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Section(
              children: [
                for (final l in Level.values)
                  Opacity(
                    opacity: lastAdmin && l != Level.admin ? .45 : 1,
                    child: Tile(
                      title: l.label,
                      subtitle: about[l],
                      chevron: false,
                      trailing: l == m.level ? AppIcon(Ic.check, color: ctx.c.primary) : null,
                      onTap: lastAdmin && l != Level.admin ? null : () => Navigator.pop(ctx, l),
                    ),
                  ),
              ],
            ),
            if (lastAdmin) const _Note('The group needs at least one admin. Make someone else an admin first.'),
          ],
        ),
      ),
    );
    if (l != null && context.mounted) afterAsk(context, ref.read(groupProvider.notifier).setLevel(m.id, l));
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
    child: Text(text, style: context.t.support),
  );
}

/// Shown in place of a screen the signed-in member isn't allowed to see.
class NotAllowed extends StatelessWidget {
  const NotAllowed({super.key, required this.title, required this.what});
  final String title, what;
  @override
  Widget build(BuildContext context) => AppPage(
    title: title,
    slivers: [
      box(const Gap(80)),
      box(
        Column(
          children: [
            Badge40(icon: Ic.lock, size: 64, background: context.c.card, foreground: context.c.muted),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text('Your group\u2019s admin hasn\u2019t given you access to $what.', style: context.t.body, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    ],
  );
}
