import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/access.dart';
import '../domain/ledger.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import 'approvals.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'access.dart';

class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final officers = g.members.where((m) => m.title != null).toList();
    final rest = g.members.where((m) => m.title == null).toList()..sort((a, b) => a.name.compareTo(b.name));
    final me = ref.watch(sessionProvider);
    final all = ref.watch(canProvider(Perm.everyoneSavings));
    Widget row(Member m) => MemberTile(group: g, member: m, showMoney: all || m.id == me, onTap: all || m.id == me ? () => context.push('/members/${m.id}') : null);
    final wide = isWide(context);
    return AppPage(
      title: 'Members',
      large: true,
      lead: Lead.none,
      wideMax: 1200,
      actions: [if (ref.watch(canProvider(Perm.editMembers))) BarAction(icon: Ic.add, tooltip: 'Add a member', onTap: () => editMember(context, ref))],
      slivers: wide
          ? [
              box(_MemberTable(group: g, members: [...officers, ...rest], me: me, showMoney: all, ids: ref.watch(canProvider(Perm.identities)), today: ref.watch(todayProvider))),
            ]
          : [
              if (officers.isNotEmpty) box(Section(title: 'Officers', children: [for (final m in officers) row(m)])),
              box(Section(title: officers.isEmpty ? null : 'Members', trailing: Text('${g.members.length} in all'), children: [for (final m in rest) row(m)])),
            ],
    );
  }
}

/// Every member on one screen, for a computer: what each has saved and owes, and whether their ID is checked.
class _MemberTable extends StatelessWidget {
  const _MemberTable({required this.group, required this.members, required this.me, required this.showMoney, required this.ids, required this.today});
  final Group group;
  final List<Member> members;
  final String? me;
  final bool showMoney, ids;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final g = group, c = context.c, t = context.t;
    return WideTable(
      columns: [
        col('Name', flex: 4),
        col('Role', flex: 3),
        col('Phone', flex: 3),
        if (showMoney) ...[col('Shares', flex: 2, end: true), col('Saved', flex: 2, end: true), col('Owes', flex: 2, end: true)],
        if (ids) col('ID', flex: 2),
      ],
      rows: [
        for (final m in members)
          [
            Row(
              children: [
                Avatar(initials: m.initials, photo: m.identity.photo, size: 32),
                const SizedBox(width: 12),
                Expanded(child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
            Text({?m.title, m.level.label}.join(' · '), style: t.support),
            Text(m.phone ?? '', style: t.support),
            if (showMoney) ...[
              Text('${g.sharesOf(m.id)}'),
              Text(money(g.savingsOf(m.id))),
              () {
                final l = g.openLoanOf(m.id);
                return Text(l == null ? '' : money(l.balance), style: TextStyle(color: l != null && l.overdueOn(today) ? c.danger : null));
              }(),
            ],
            if (ids)
              switch (m.identity.state) {
                IdState.checked => const Pill('Checked', tone: Tone.good),
                IdState.unchecked => const Pill('Not checked', tone: Tone.warn),
                IdState.missing => const Pill('Missing', tone: Tone.bad),
              },
          ],
      ],
      onTap: (i) {
        final m = members[i];
        if (showMoney || m.id == me) context.push('/members/${m.id}');
      },
    );
  }
}

class MemberTile extends ConsumerWidget {
  const MemberTile({super.key, required this.group, required this.member, this.onTap, this.showMoney = true});
  final Group group;
  final Member member;
  final VoidCallback? onTap;
  final bool showMoney;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = group, m = member;
    final loan = showMoney ? g.openLoanOf(m.id) : null;
    final late = loan != null && loan.overdueOn(ref.watch(todayProvider));
    final ids = ref.watch(canProvider(Perm.identities));
    final idNote = !ids
        ? null
        : switch (m.identity.state) {
            IdState.missing => 'No ID yet',
            IdState.unchecked => 'ID not checked',
            IdState.checked => null,
          };
    final bits = [?m.title, if (m.roles.contains(Role.keyHolder)) 'Key holder', if (loan != null) 'Owes ${money(loan.balance)}', ?idNote];
    return Tile(
      leading: Avatar(initials: m.initials, photo: m.identity.photo),
      title: m.name,
      subtitle: bits.isEmpty ? null : bits.join(' · '),
      subtitleColor: late ? context.c.danger : null,
      trailing: showMoney ? Amount(g.savingsOf(m.id)) : null,
      trailingSub: showMoney ? plural(g.sharesOf(m.id), 'share') : null,
      onTap: onTap,
    );
  }
}

/// A member's passbook: what they have saved, what they owe, and each meeting.
class MemberScreen extends ConsumerWidget {
  const MemberScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final today = ref.watch(todayProvider);
    final m = g.member(id);
    final self = ref.watch(sessionProvider) == id;
    if (!self && !ref.watch(canProvider(Perm.everyoneSavings))) return NotAllowed(title: m.name, what: 'other members\u2019 savings');
    final cur = g.rules.currency;
    final loan = self || ref.watch(canProvider(Perm.everyoneLoans)) ? g.openLoanOf(id) : null;
    final edit = ref.watch(canProvider(Perm.editMembers));
    final c = context.c;
    return AppPage(
      title: m.name,
      actions: [
        if (edit)
          BarAction(
            icon: Ic.edit,
            tooltip: 'Edit',
            onTap: () => editMember(context, ref, member: m),
          ),
      ],
      slivers: [
        box(
          SummaryCard(
            label: 'Saved this cycle',
            value: cur.format(g.savingsOf(id)),
            children: [
              Figures(items: [('Shares', '${g.sharesOf(id)}'), loan != null ? ('Owes', money(loan.balance)) : ('Can borrow', money(g.loanCap(id)))]),
            ],
          ),
        ),
        if (loan != null)
          box(
            Section(
              title: 'Loan',
              children: [LoanTile(group: g, loan: loan, today: today, showName: false, onTap: () => context.go('/loans/${loan.id}'))],
            ),
          ),
        if (self || ref.watch(canProvider(Perm.identities))) box(IdentitySection(group: g, member: m, canEdit: edit && !self)),
        box(
          Section(
            title: 'Passbook',
            children: [
              for (final mt in g.meetings.reversed)
                () {
                  final a = mt.attendance[id];
                  final s = mt.shares[id] ?? 0;
                  final fines = mt.fines.where((f) => f.memberId == id).fold(0, (x, f) => x + f.amount);
                  final note = [
                    switch (a) {
                      Attend.late => 'Late',
                      Attend.sent => 'Sent someone',
                      Attend.absent => 'Absent',
                      _ => null,
                    },
                    if (fines > 0) 'fined ${money(fines)}',
                  ].whereType<String>().join(', ');
                  return Tile(
                    dense: true,
                    title: 'Meeting ${mt.number}',
                    subtitle: note.isEmpty ? day(mt.date) : '${day(mt.date)} · $note',
                    subtitleColor: a == Attend.absent ? c.danger : null,
                    trailing: s == 0 ? Text('—', style: context.t.support) : Amount(s * g.rules.shareValue),
                    trailingSub: s == 0 ? null : plural(s, 'share'),
                  );
                }(),
            ],
          ),
        ),
        box(
          Section(
            title: 'Details',
            children: [
              if (m.phone != null)
                Tile(
                  leading: const Badge40(icon: Ic.phone),
                  title: phone(m.phone!),
                  subtitle: 'Phone',
                ),
              Tile(
                leading: const Badge40(icon: Ic.person),
                title: m.roles.isEmpty ? 'Member' : m.roles.map((r) => r.label).join(', '),
                subtitle: 'Role',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A loan in a list: who, when it's due, what's left.
class LoanTile extends StatelessWidget {
  const LoanTile({super.key, required this.group, required this.loan, required this.today, this.showName = true, this.onTap});
  final Group group;
  final Loan loan;
  final DateTime today;
  final bool showName;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c, l = loan;
    final m = group.member(l.memberId);
    final late = l.overdueOn(today);
    final when = l.repaid
        ? 'Repaid ${day(l.payments.last.date)}'
        : late
        ? 'Was due ${day(l.due)}'
        : 'Due ${day(l.due)}';
    return Tile(
      leading: showName
          ? Badge40(text: m.initials, background: late ? c.dangerSoft : null, foreground: late ? c.onDangerSoft : null)
          : Badge40(icon: Ic.loans, background: late ? c.dangerSoft : null, foreground: late ? c.onDangerSoft : null),
      title: showName ? m.name : '${money(l.amount)} borrowed',
      subtitle: when,
      subtitleColor: late ? c.danger : null,
      trailing: Amount(l.repaid ? l.total : l.balance),
      trailingSub: l.repaid ? 'paid' : 'of ${moneyShort(l.total)}',
      onTap: onTap,
    );
  }
}

/// What the group knows of who a member is, for the officers allowed to see it and for the member.
class IdentitySection extends ConsumerStatefulWidget {
  const IdentitySection({super.key, required this.group, required this.member, required this.canEdit});
  final Group group;
  final Member member;
  final bool canEdit;
  @override
  ConsumerState<IdentitySection> createState() => _IdentitySectionState();
}

class _IdentitySectionState extends ConsumerState<IdentitySection> {
  var show = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.group, m = widget.member, id = m.identity;
    final c = context.c, t = context.t;
    final checker = id.checkedBy == null ? null : g.members.where((x) => x.id == id.checkedBy).firstOrNull;
    return Section(
      title: 'Identity',
      trailing: switch (id.state) {
        IdState.checked => const Pill('Checked', tone: Tone.good),
        IdState.unchecked => const Pill('Not checked', tone: Tone.warn),
        IdState.missing => const Pill('Missing', tone: Tone.bad),
      },
      children: [
        if (id.photo != null || id.idFront != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Avatar(initials: m.initials, photo: id.photo, size: 72),
                const SizedBox(width: 16),
                Expanded(
                  child: _Card(ref: id.idFront, label: 'Front', name: m.name, nin: id.nin),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Card(ref: id.idBack, label: 'Back'),
                ),
              ],
            ),
          ),
        if (id.nin != null)
          Tile(
            dense: true,
            title: 'National ID',
            trailing: Text(show ? id.nin! : id.ninMasked!, style: t.amount.copyWith(letterSpacing: show ? .5 : 1.5)),
            chevron: false,
            onTap: () => setState(() => show = !show),
          ),
        if (id.born != null) Tile(dense: true, title: 'Born', trailing: Text(dayYear(id.born!))),
        if (id.lives != null) Tile(dense: true, title: 'Lives in', trailing: Text(id.lives!)),
        if (id.kin != null) Tile(dense: true, title: 'Next of kin', subtitle: id.kinPhone == null ? null : phone(id.kinPhone!), trailing: Text(id.kin!)),
        if (checker != null && id.checkedOn != null)
          Tile(
            dense: true,
            leading: Badge40(icon: Ic.verified, size: 32, background: c.mint, foreground: c.onMint),
            title: 'Card checked in person',
            subtitle: 'By ${checker.name}, ${day(id.checkedOn!)}',
          ),
        if (id.state == IdState.missing && widget.canEdit)
          Tile(
            leading: const Badge40(icon: Ic.camera),
            title: 'Add photo and ID',
            subtitle: 'Missing: ${[if (id.photo == null) 'photo', if (id.nin == null) 'ID number', if (id.idFront == null) 'card'].join(', ')}',
            onTap: () => editMember(context, ref, member: m),
          ),
        if (id.state == IdState.unchecked && widget.canEdit)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: MainButton(
              'Mark ID as checked',
              tone: true,
              onTap: () async {
                if (await confirm(
                  context,
                  title: 'Did you compare the card with ${m.firstName} in person?',
                  body: 'Your name goes in the audit trail as the one who checked.',
                  action: 'Yes, checked',
                )) {
                  ref.read(groupProvider.notifier).checkIdentity(m.id);
                }
              },
            ),
          ),
      ],
    );
  }
}

/// A photo of an ID card side, or a drawn card in the practice group.
class _Card extends StatelessWidget {
  const _Card({required this.ref, required this.label, this.name, this.nin});
  final String? ref, name, nin;
  final String label;
  @override
  Widget build(BuildContext context) {
    final c = context.c, t = context.t;
    final drawn = Container(
      color: c.card,
      padding: const EdgeInsets.all(6),
      child: name == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 4; i++) ...[Container(height: 3, width: i.isEven ? 60 : 44, color: c.line), const SizedBox(height: 5)],
                const Spacer(),
                Container(height: 10, color: c.line),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 18,
                  height: 24,
                  decoration: BoxDecoration(color: c.heroSoft, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'UGANDA',
                        style: t.label.copyWith(fontSize: 6, fontWeight: FontWeight.w700, color: c.muted, height: 1.1),
                      ),
                      const SizedBox(height: 3),
                      Container(height: 3, width: 40, color: c.line),
                      const SizedBox(height: 3),
                      Container(height: 3, width: 30, color: c.line),
                    ],
                  ),
                ),
              ],
            ),
    );
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1.58,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: ref == null
                ? Container(
                    color: c.card,
                    alignment: Alignment.center,
                    child: AppIcon(Ic.camera, color: c.outline, size: 20),
                  )
                : RefImage(ref!, placeholder: drawn),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: t.label),
      ],
    );
  }
}

/// Opens the camera; the front camera for a face, the back one for a card.
Future<String?> takePhoto({bool face = false}) async {
  final x = await ImagePicker().pickImage(source: ImageSource.camera, preferredCameraDevice: face ? CameraDevice.front : CameraDevice.rear, maxWidth: 1600, imageQuality: 85);
  return x?.path;
}

/// Adds a member, or changes one.
Future<void> editMember(BuildContext context, WidgetRef ref, {Member? member}) async {
  final g = ref.read(groupProvider)!;
  final m = await showSheet<Member>(
    context,
    title: member == null ? 'New member' : 'Edit member',
    builder: (_) => MemberForm(member: member, nextId: 'm${g.members.length}${DateTime.now().microsecond}'),
  );
  if (m != null && context.mounted) afterAsk(context, ref.read(groupProvider.notifier).saveMember(m));
}

class MemberForm extends StatefulWidget {
  const MemberForm({super.key, this.member, required this.nextId});
  final Member? member;
  final String nextId;
  @override
  State<MemberForm> createState() => _MemberFormState();
}

class _MemberFormState extends State<MemberForm> {
  late final name = TextEditingController(text: widget.member?.name);
  late final tel = TextEditingController(text: widget.member?.phone);
  late Set<Role> roles = {...?widget.member?.roles};
  late final Identity id0 = widget.member?.identity ?? const Identity();
  late final nin = TextEditingController(text: id0.nin);
  late final born = TextEditingController(text: id0.born == null ? null : _dmy(id0.born!));
  late final lives = TextEditingController(text: id0.lives);
  late final kin = TextEditingController(text: id0.kin);
  late final kinTel = TextEditingController(text: id0.kinPhone);
  late String? photo = id0.photo, front = id0.idFront, back = id0.idBack;

  static String _dmy(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  static DateTime? _parse(String s) {
    final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(s.trim());
    if (m == null) return null;
    final d = DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
    return d.month == int.parse(m[2]!) && d.year > 1900 ? d : null;
  }

  /// A Ugandan national ID number: CM or CF, then 12 letters and digits.
  static bool _ninOk(String s) => s.isEmpty || RegExp(r'^C[MF][A-Z0-9]{12}$').hasMatch(s);

  @override
  void dispose() {
    for (final c in [name, tel, nin, born, lives, kin, kinTel]) {
      c.dispose();
    }
    super.dispose();
  }

  Identity get identity {
    String? v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final changedCard = v(nin) != id0.nin || photo != id0.photo || front != id0.idFront || back != id0.idBack;
    return Identity(
      nin: v(nin)?.toUpperCase(),
      born: _parse(born.text),
      lives: v(lives),
      kin: v(kin),
      kinPhone: v(kinTel),
      photo: photo,
      idFront: front,
      idBack: back,
      checkedBy: changedCard ? null : id0.checkedBy,
      checkedOn: changedCard ? null : id0.checkedOn,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ninOk = _ninOk(nin.text.trim().toUpperCase());
    final bornOk = born.text.trim().isEmpty || _parse(born.text) != null;
    final ok = name.text.trim().isNotEmpty && ninOk && bornOk;
    final c = context.c, t = context.t;
    final initials = name.text.trim().isEmpty ? '' : Member(id: '', name: name.text.trim()).initials;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Avatar(initials: initials, photo: photo, size: 64),
                const SizedBox(width: 16),
                SmallButton(
                  photo == null ? 'Take photo' : 'Retake',
                  onTap: () async {
                    final p = await takePhoto(face: true);
                    if (p != null) setState(() => photo = p);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              children: [
                Field(label: 'Name', controller: name, autofocus: widget.member == null, maxLength: Limits.name, capitalize: TextCapitalization.words, onChanged: (_) => setState(() {})),
                const SizedBox(height: 16),
                Field(label: 'Phone', controller: tel, keyboard: TextInputType.phone, maxLength: 16),
              ],
            ),
          ),
          Section(
            title: 'Identity',
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Field(
                      label: 'National ID number',
                      hint: 'CF…',
                      controller: nin,
                      maxLength: 14,
                      capitalize: TextCapitalization.characters,
                      formatters: [FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]'))],
                      onChanged: (_) => setState(() {}),
                    ),
                    if (!ninOk)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 4),
                        child: Text('An ID number starts CM or CF and has 14 letters and digits', style: t.support.copyWith(color: c.danger)),
                      ),
                    const SizedBox(height: 16),
                    Field(label: 'Date of birth', hint: 'DD/MM/YYYY', controller: born, keyboard: TextInputType.datetime, maxLength: 10, onChanged: (_) => setState(() {})),
                    if (!bornOk)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 4),
                        child: Text('Write it as day/month/year, like 04/07/1986', style: t.support.copyWith(color: c.danger)),
                      ),
                    const SizedBox(height: 16),
                    Field(label: 'Lives in', hint: 'Village or area', controller: lives, maxLength: Limits.name, capitalize: TextCapitalization.words),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        for (final (label, value, set) in [('Front of card', front, (String p) => front = p), ('Back of card', back, (String p) => back = p)]) ...[
                          if (label.startsWith('Back')) const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              onTap: () async {
                                final p = await takePhoto();
                                if (p != null) setState(() => set(p));
                              },
                              child: _Card(
                                ref: value,
                                label: value == null ? 'Photograph the $label'.replaceFirst('Photograph the F', 'Photograph the f').replaceFirst('Photograph the B', 'Photograph the b') : label,
                                name: label.startsWith('Front') ? name.text : null,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Section(
            title: 'Next of kin',
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  children: [
                    Field(label: 'Name', controller: kin, maxLength: Limits.name, capitalize: TextCapitalization.words),
                    const SizedBox(height: 16),
                    Field(label: 'Phone', controller: kinTel, keyboard: TextInputType.phone, maxLength: 16),
                  ],
                ),
              ),
            ],
          ),
          Section(
            title: 'Role',
            children: [
              for (final r in Role.values)
                Tile(
                  dense: true,
                  title: r.label,
                  trailing: Toggle(value: roles.contains(r), onChanged: (on) => setState(() => on ? roles.add(r) : roles.remove(r))),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: MainButton(
              widget.member == null ? 'Add member' : 'Save',
              onTap: ok
                  ? () => Navigator.pop(
                      context,
                      (widget.member ?? Member(id: widget.nextId, name: '')).copyWith(
                        name: name.text.trim(),
                        phone: tel.text.trim().isEmpty ? null : tel.text.trim(),
                        roles: roles,
                        identity: identity,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
