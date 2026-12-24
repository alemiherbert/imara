import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'members.dart';

/// Starting a group: its name, the few rules it needs on day one, and who is in it.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});
  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  static const currencies = [Currency('UGX', 'UGX\u00a0', 0), Currency('KES', 'KES\u00a0', 0), Currency('TZS', 'TZS\u00a0', 0), Currency('RWF', 'RWF\u00a0', 0), Currency('USD', '\$', 2)];

  final name = TextEditingController();
  late Rules rules = Rules(currency: currencies.first, shareValue: 2000, socialFund: 1000, weekday: DateTime.now().weekday);
  final members = <Member>[];

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> pick<T>(String title, List<(T, String)> options, T value, void Function(T) set) async {
    final v = await showSheet<T>(
      context,
      title: title,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Section(
          children: [
            for (final (o, label) in options)
              Tile(
                dense: true,
                title: label,
                chevron: false,
                trailing: o == value ? AppIcon(Ic.check, color: ctx.c.primary) : null,
                onTap: () => Navigator.pop(ctx, o),
              ),
          ],
        ),
      ),
    );
    if (v != null) setState(() => set(v));
  }

  Future<void> amount(String title, int value, void Function(int) set) async {
    final v = await askAmount(context, title: title, currency: rules.currency, initial: value, allowZero: false);
    if (v != null) setState(() => set(v));
  }

  Future<void> addMember([Member? m]) async {
    final r = await showSheet<Member>(
      context,
      title: m == null ? 'New member' : 'Edit member',
      builder: (_) => MemberForm(member: m, nextId: 'm${members.length}'),
    );
    if (r == null) return;
    setState(() {
      final i = members.indexWhere((x) => x.id == r.id);
      i < 0 ? members.add(r) : members[i] = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = rules, cur = r.currency;
    final ok = name.text.trim().isNotEmpty && members.isNotEmpty;
    final today = ref.watch(todayProvider);
    return AppPage(
      title: 'New group',
      lead: Lead.close,
      slivers: [
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Field(label: 'Group name', controller: name, autofocus: true, maxLength: Limits.name, capitalize: TextCapitalization.words, onChanged: (_) => setState(() {})),
          ),
        ),
        box(
          Section(
            title: 'Rules',
            children: [
              Tile(
                dense: true,
                title: 'Currency',
                trailing: Text(cur.code),
                onTap: () => pick('Currency', [for (final c in currencies) (c, c.code)], cur, (v) => rules = r.copyWith(currency: v)),
              ),
              Tile(
                dense: true,
                title: 'A share costs',
                trailing: Amount(r.shareValue),
                onTap: () => amount('A share costs', r.shareValue, (v) => rules = r.copyWith(shareValue: v)),
              ),
              Tile(
                dense: true,
                title: 'Social fund each meeting',
                trailing: Amount(r.socialFund),
                onTap: () => amount('Social fund each meeting', r.socialFund, (v) => rules = r.copyWith(socialFund: v)),
              ),
              Tile(
                dense: true,
                title: 'Service charge',
                trailing: Text('${pct(r.chargeBp)} a month'),
                onTap: () => pick(
                  'Service charge a month',
                  [
                    for (final bp in [300, 500, 1000, 1500, 2000]) (bp, pct(bp)),
                  ],
                  r.chargeBp,
                  (v) => rules = r.copyWith(chargeBp: v),
                ),
              ),
              Tile(
                dense: true,
                title: 'Meets on',
                trailing: Text(weekdayName(r.weekday)),
                onTap: () => pick('Meets on', [for (var d = 1; d <= 7; d++) (d, weekdayName(d))], r.weekday, (v) => rules = r.copyWith(weekday: v)),
              ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Members',
            trailing: members.isEmpty ? null : Text('${members.length}'),
            children: [
              for (final m in members)
                Tile(
                  leading: Badge40(text: m.initials),
                  title: m.name,
                  subtitle: m.roles.isEmpty ? (m.phone == null ? null : phone(m.phone!)) : m.roles.map((x) => x.label).join(', '),
                  onTap: () => addMember(m),
                ),
              Tile(
                leading: const Badge40(icon: Ic.add),
                title: 'Add a member',
                chevron: false,
                onTap: addMember,
              ),
            ],
          ),
        ),
      ],
      bottom: MainButton(
        'Start the group',
        onTap: !ok
            ? null
            : () {
                ref
                    .read(groupProvider.notifier)
                    .create(
                      Group(
                        id: 'g${DateTime.now().millisecondsSinceEpoch}',
                        name: name.text.trim(),
                        rules: rules,
                        cycle: Cycle(number: 1, start: today),
                        members: List.of(members),
                      ),
                    );
                if (context.canPop()) context.pop();
              },
      ),
    );
  }
}
