import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/store.dart';
import 'features/access.dart';
import 'features/approvals.dart';
import 'features/audit.dart';
import 'features/home.dart';
import 'features/loans.dart';
import 'features/meeting.dart';
import 'features/meetings.dart';
import 'features/look.dart';
import 'features/members.dart';
import 'features/rules.dart';
import 'features/setup.dart';
import 'features/shareout.dart';
import 'features/welcome.dart';
import 'features/sidebar.dart';
import 'ui/kit.dart';
import 'ui/theme.dart';

final rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final listen = ValueNotifier(0);
  ref.listen(groupProvider, (_, _) => listen.value++);
  ref.onDispose(listen.dispose);
  CustomTransitionPage<void> modal(Widget child, GoRouterState s) => CustomTransitionPage(
    key: s.pageKey,
    fullscreenDialog: true,
    child: child,
    transitionsBuilder: (context, a, _, child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  );
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/',
    refreshListenable: listen,
    redirect: (context, s) {
      final has = ref.read(groupProvider) != null;
      final open = s.matchedLocation == '/welcome' || s.matchedLocation.startsWith('/setup');
      if (!has && !open) return '/welcome';
      if (has && open) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/setup', pageBuilder: (_, s) => modal(const SetupScreen(), s)),
      GoRoute(path: '/meeting', parentNavigatorKey: rootKey, pageBuilder: (_, s) => modal(const MeetingScreen(), s)),
      GoRoute(path: '/shareout', parentNavigatorKey: rootKey, builder: (_, _) => const ShareOutScreen()),
      GoRoute(path: '/rules', parentNavigatorKey: rootKey, builder: (_, _) => const RulesScreen()),
      GoRoute(path: '/access', parentNavigatorKey: rootKey, builder: (_, _) => const AccessScreen()),
      GoRoute(path: '/audit', parentNavigatorKey: rootKey, builder: (_, _) => const AuditScreen()),
      GoRoute(path: '/look', parentNavigatorKey: rootKey, builder: (_, _) => const LookScreen()),
      GoRoute(path: '/approvals', parentNavigatorKey: rootKey, builder: (_, _) => const ApprovalsScreen()),
      GoRoute(
        path: '/approvals/:id',
        parentNavigatorKey: rootKey,
        builder: (_, s) => RequestScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(path: '/approvals-setup', parentNavigatorKey: rootKey, builder: (_, _) => const ApprovalSetupScreen()),
      // On a computer the admin pages sit beside the sidebar instead of over it.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Shell(shell: shell, location: state.uri.path),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'meetings',
                    builder: (_, _) => const MeetingsScreen(),
                    routes: [
                      GoRoute(
                        path: ':n',
                        builder: (_, s) => MeetingRecordScreen(number: int.parse(s.pathParameters['n']!)),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/members',
                builder: (_, _) => const MembersScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => MemberScreen(id: s.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/loans',
                builder: (_, _) => const LoansScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => LoanScreen(id: s.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/desk/settings', builder: (_, _) => const RulesScreen()),
              GoRoute(path: '/desk/access', builder: (_, _) => const AccessScreen()),
              GoRoute(path: '/desk/audit', builder: (_, _) => const AuditScreen()),
              GoRoute(path: '/desk/look', builder: (_, _) => const LookScreen()),
              GoRoute(
                path: '/desk/approvals',
                builder: (_, _) => const ApprovalsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => RequestScreen(id: s.pathParameters['id']!),
                  ),
                ],
              ),
              GoRoute(path: '/desk/approvals-setup', builder: (_, _) => const ApprovalSetupScreen()),
            ],
          ),
        ],
      ),
    ],
  );
});

/// The three tabs: Group, Members, Loans.
class Shell extends StatelessWidget {
  const Shell({super.key, required this.shell, this.location = '/'});
  final StatefulNavigationShell shell;
  final String location;

  static const tabs = [(Ic.home, 'Group'), (Ic.people, 'Members'), (Ic.loans, 'Loans')];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (hasSidebar(context)) {
      return Scaffold(
        backgroundColor: c.bg,
        body: Row(
          children: [
            Sidebar(location: location),
            Container(width: 1, color: c.line),
            Expanded(child: shell),
          ],
        ),
      );
    }
    final at = shell.currentIndex.clamp(0, tabs.length - 1);
    void go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);
    if (context.ios) {
      return Scaffold(
        backgroundColor: c.bg,
        body: shell,
        bottomNavigationBar: CupertinoTabBar(
          currentIndex: at,
          onTap: go,
          activeColor: c.primary,
          inactiveColor: c.outline,
          backgroundColor: c.bg.withValues(alpha: .92),
          border: Border(top: BorderSide(color: c.line, width: .5)),
          items: [
            for (final (i, (ic, label)) in tabs.indexed)
              BottomNavigationBarItem(
                icon: AppIcon(ic, on: i == at, size: 26),
                label: label,
              ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: c.bg,
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: at,
        onDestinationSelected: go,
        backgroundColor: c.card,
        indicatorColor: c.mint,
        surfaceTintColor: Colors.transparent,
        destinations: [
          for (final (ic, label) in tabs)
            NavigationDestination(
              icon: AppIcon(ic),
              selectedIcon: AppIcon(ic, on: true, color: c.onMint),
              label: label,
            ),
        ],
      ),
    );
  }
}

class ImaraApp extends ConsumerWidget {
  const ImaraApp({super.key, this.platform});

  /// Forces one platform's look (the web preview and the screenshot tests).
  final TargetPlatform? platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = platform ?? defaultTargetPlatform;
    final g = ref.watch(groupProvider);
    final colour = g?.brand.colour;
    return MaterialApp.router(
      title: g?.brand.shortName ?? g?.name ?? 'Imara',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, p, colour: colour),
      darkTheme: buildTheme(Brightness.dark, p, colour: colour),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
