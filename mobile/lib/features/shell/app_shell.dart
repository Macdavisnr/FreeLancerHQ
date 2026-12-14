import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../auth/face_id_offer.dart';
import '../clients/clients_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../invoices/invoices_screen.dart';
import '../more/more_screen.dart';
import '../projects/projects_screen.dart';

/// The bottom tab bar: Home, Invoices, Clients, Projects, More.
///
/// Each tab has its own Navigator, so a page opened from a tab (e.g. Expenses from More)
/// keeps the tab bar visible. Detail screens use the root navigator and cover it.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  final _navigators = List.generate(5, (_) => GlobalKey<NavigatorState>());

  // Lucide has no filled icons: the selected tab shows by its colour.
  static const _tabs = <(IconData, String, Widget)>[
    (LucideIcons.layoutDashboard, 'Home', DashboardScreen()),
    (LucideIcons.fileText, 'Invoices', InvoicesScreen()),
    (LucideIcons.users, 'Clients', ClientsScreen()),
    (LucideIcons.folderKanban, 'Projects', ProjectsScreen()),
    (LucideIcons.menu, 'More', MoreScreen()),
  ];

  @override
  void initState() {
    super.initState();
    context.read<AppSettings>().load();
    // Just logged in with a password? Offer Face ID once the dashboard is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeOfferFaceId(context);
    });
  }

  void _select(int i) {
    if (i == _index) {
      // Tapping the current tab goes back to its first page.
      _navigators[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _index = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final nav = _navigators[_index].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
        } else if (_index != 0) {
          setState(() => _index = 0);
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              // IndexedStack keeps hidden tabs alive; TickerMode pauses their animations meanwhile.
              TickerMode(
                enabled: i == _index,
                child: Navigator(
                  key: _navigators[i],
                  onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _tabs[i].$3),
                ),
              ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEDEEF4)))),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            destinations: [
              for (final (icon, label, _) in _tabs) NavigationDestination(icon: Icon(icon), label: label),
            ],
          ),
        ),
      ),
    );
  }
}
