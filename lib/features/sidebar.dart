import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../domain/access.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'look.dart';

/// Opens one of the group's admin pages: beside the sidebar on a computer, over the app on a phone.
void openPage(BuildContext context, String page) => isWide(context) ? context.go('/desk/$page') : context.push('/$page');

/// The computer screen's navigation: the group's own mark and name, its pages, and who is signed in.
class Sidebar extends ConsumerWidget {
  const Sidebar({super.key, required this.location});
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final me = ref.watch(meProvider);
    final c = context.c, t = context.t;
    final at = location;
    bool can(Perm p) => ref.watch(canProvider(p));
    final admin = ref.watch(isAdminProvider);
    final items = [('/', Ic.home, 'Group'), ('/members', Ic.people, 'Members'), ('/loans', Ic.loans, 'Loans'), if (can(Perm.meetingRecords)) ('/meetings', Ic.meetings, 'Meetings')];
    final manage = [
      if (admin) ('/desk/access', Ic.shield, 'Who can see what'),
      if (can(Perm.auditTrail)) ('/desk/audit', Ic.history, 'Audit trail'),
      if (admin) ('/desk/look', Ic.palette, 'Name, colours and logo'),
      ('/desk/settings', Ic.settings, 'Settings'),
    ];
    bool on(String path) => path == '/' ? at == '/' : at.startsWith(path);
    Widget item((String, Ic, String) x) {
      final (path, ic, label) = x;
      final sel = on(path);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
        child: Material(
          color: sel ? c.mint : Colors.transparent,
          borderRadius: BorderRadius.circular(context.ios ? 8 : 24),
          child: InkWell(
            borderRadius: BorderRadius.circular(context.ios ? 8 : 24),
            onTap: () => context.go(path),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                children: [
                  AppIcon(ic, on: sel, size: 22, color: sel ? c.onMint : c.muted),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      style: t.body.copyWith(color: sel ? c.onMint : c.text, fontWeight: sel ? FontWeight.w600 : null),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 264,
      child: ColoredBox(
        color: context.ios ? c.bg : c.card,
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 20, 24),
                child: Row(
                  children: [
                    const GroupMark(size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(g.name, style: t.headline, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              for (final x in items) item(x),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 20, 8),
                child: Text('Manage', style: t.section),
              ),
              for (final x in manage) item(x),
              const Spacer(),
              if (me != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Row(
                    children: [
                      Avatar(initials: me.initials, photo: me.identity.photo, size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(me.name, style: t.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(me.level.label, style: t.label),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
