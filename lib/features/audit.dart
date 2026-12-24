import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../core/format.dart';
import '../data/store.dart';
import '../domain/access.dart';
import '../domain/audit.dart';
import '../domain/model.dart';
import '../print/audit_pdf.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'access.dart';

enum _Filter { all, meetings, loans, members, access }

/// Everything done to the group's records, newest first. Read-only: there is nothing here to edit.
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});
  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  _Filter filter = _Filter.all;

  bool _keep(AuditEntry e) => switch (filter) {
    _Filter.all => true,
    _Filter.meetings => e.kind == AuditKind.meeting,
    _Filter.loans => e.kind == AuditKind.loan,
    _Filter.members => e.kind == AuditKind.member,
    _Filter.access => e.kind == AuditKind.access || e.kind == AuditKind.rules || e.kind == AuditKind.group || e.kind == AuditKind.approval,
  };

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(canProvider(Perm.auditTrail))) return const NotAllowed(title: 'Audit trail', what: 'the audit trail');
    final g = ref.watch(groupProvider)!;
    final c = context.c, t = context.t;
    final broken = firstBreak(g.audit);
    final shown = g.audit.reversed.where(_keep).toList();
    final days = <DateTime, List<AuditEntry>>{};
    for (final e in shown) {
      days.putIfAbsent(DateTime(e.at.year, e.at.month, e.at.day), () => []).add(e);
    }
    final wide = isWide(context);
    String byName(String id) => g.members.where((m) => m.id == id).firstOrNull?.name ?? 'Unknown';
    return AppPage(
      title: 'Audit trail',
      wideMax: 1200,
      actions: [BarAction(icon: Ic.print, tooltip: 'Print', onTap: () => printAudit(context, ref))],
      slivers: [
        box(
          Section(
            children: [
              Tile(
                leading: Badge40(icon: broken == null ? Ic.verified : Ic.warn, background: broken == null ? c.mint : c.dangerSoft, foreground: broken == null ? c.onMint : c.onDangerSoft),
                title: broken == null ? 'Nothing has been changed' : 'Entry ${broken + 1} has been changed',
                subtitle: broken == null ? '${plural(g.audit.length, 'entry', 'entries')} since ${day(g.audit.first.at)}' : 'It no longer matches its fingerprint',
                subtitleColor: broken == null ? null : c.danger,
              ),
            ],
          ),
        ),
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: ChipRow<_Filter>(
              options: const [(_Filter.all, 'All'), (_Filter.meetings, 'Meetings'), (_Filter.loans, 'Loans'), (_Filter.members, 'Members'), (_Filter.access, 'Rules and access')],
              value: filter,
              onChanged: (f) => setState(() => filter = f),
            ),
          ),
        ),
        if (wide) ...[
          box(const Gap(16)),
          box(
            WideTable(
              columns: [col('No.', flex: 1), col('When', flex: 3), col('By', flex: 3), col('What', flex: 8), col('Fingerprint', flex: 2)],
              rows: [
                for (final e in shown)
                  [
                    Text('${e.seq}', style: t.support),
                    Text(DateFormat('d MMM yyyy, HH:mm').format(e.at), style: t.support),
                    Text(byName(e.by)),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(e.what, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (e.detail.isNotEmpty) Text(e.detail, style: t.support, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                    Text(e.short, style: t.support),
                  ],
              ],
              onTap: (i) => _details(context, g, shown[i], byName(shown[i].by)),
            ),
          ),
        ] else
          for (final MapEntry(key: d, value: list) in days.entries)
            box(
              Section(
                title: dayLong(d),
                children: [for (final e in list) _EntryRow(group: g, entry: e)],
              ),
            ),
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 16, 32, 0),
            child: Text('Entries can\u2019t be changed or removed. A correction is written as a new entry.', style: t.support, textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.group, required this.entry});
  final Group group;
  final AuditEntry entry;
  @override
  Widget build(BuildContext context) {
    final e = entry, t = context.t;
    final by = group.members.where((m) => m.id == e.by).firstOrNull?.name ?? 'Unknown';
    return InkWell(
      onTap: () => _details(context, group, e, by),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 48,
              child: Text(DateFormat('HH:mm').format(e.at), style: t.support.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.what, style: t.body),
                  if (e.detail.isNotEmpty) Text(e.detail, style: t.support, maxLines: 3, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(by, style: t.label),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _details(BuildContext context, Group g, AuditEntry e, String by) {
  showSheet<void>(
    context,
    title: 'Entry ${e.seq}',
    builder: (ctx) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.what, style: ctx.t.headline),
                if (e.detail.isNotEmpty) ...[const SizedBox(height: 4), Text(e.detail, style: ctx.t.body)],
              ],
            ),
          ),
          Section(
            children: [
              Tile(dense: true, title: 'By', trailing: Text(by)),
              Tile(dense: true, title: 'When', trailing: Text(DateFormat('d MMM yyyy, HH:mm').format(e.at))),
              Tile(
                dense: true,
                title: 'Fingerprint',
                trailing: Text(e.short, style: ctx.t.amount),
              ),
              Tile(
                dense: true,
                title: 'Follows',
                trailing: Text(e.prev.isEmpty ? 'First entry' : e.prev.substring(0, 8), style: ctx.t.amount),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
            child: Text('The fingerprint is worked out from this entry and the one before it, so a change anywhere shows up.', style: ctx.t.support),
          ),
        ],
      ),
    ),
  );
}

/// Opens the phone's or computer's print dialog with the whole trail; it can also be saved as a PDF there.
Future<void> printAudit(BuildContext context, WidgetRef ref) async {
  final g = ref.read(groupProvider)!;
  final me = ref.read(meProvider);
  final regular = await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
  final medium = await rootBundle.load('assets/fonts/Roboto-Medium.ttf');
  await Printing.layoutPdf(
    name: '${g.name} audit trail',
    onLayout: (_) => auditPdf(g, printedBy: me?.name ?? 'Unknown', printedAt: DateTime.now(), regular: regular, medium: medium, colour: g.brand.colour),
  );
}
