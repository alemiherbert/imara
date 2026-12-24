import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c, t = context.t;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(flex: 3),
              const Mark(size: 72),
              const SizedBox(height: 28),
              Text('Imara', style: t.big.copyWith(fontSize: 44, height: 1.1)),
              const SizedBox(height: 8),
              Text('Your savings group’s box, shares and loans, kept straight.', style: t.body.copyWith(color: c.muted)),
              const Spacer(flex: 4),
              MainButton('Start a group', onTap: () => context.push('/setup')),
              const SizedBox(height: 12),
              MainButton('Try a practice group', tone: true, onTap: () => ref.read(groupProvider.notifier).openDemo()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Imara's mark: the group's box with its three locks.
class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 72});
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(size * .28)),
      child: CustomPaint(painter: _MarkPainter(c.onHero, c.brass)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.line, this.lock);
  final Color line, lock;
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(w * .2, w * .3, w * .6, w * .44), Radius.circular(w * .06));
    canvas.drawRRect(
      box,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .055,
    );
    canvas.drawLine(
      Offset(w * .2, w * .44),
      Offset(w * .8, w * .44),
      Paint()
        ..color = line
        ..strokeWidth = w * .055,
    );
    final dot = Paint()..color = lock;
    for (final x in [.35, .5, .65]) {
      canvas.drawCircle(Offset(w * x, w * .58), w * .052, dot);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.line != line || old.lock != lock;
}
