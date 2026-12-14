import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'client_api.dart';
import 'client_detail_screen.dart';
import 'client_form_screen.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final api = context.read<ClientApi>();
    final text = Theme.of(context).textTheme;
    final currency = context.watch<AppSettings>().currency;

    return Scaffold(
      floatingActionButton: FloatingActionButton.large(
        // All tabs stay alive, so several "+" buttons are on screen at once as far as Flutter
        // knows; with the default shared hero tag, opening any full screen made them clash.
        heroTag: null,
        tooltip: 'Add client',
        onPressed: () => pushScreen(context, const ClientFormScreen()),
        child: const Icon(LucideIcons.plus, size: 32),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageTitle('Clients'),
            Padding(
              padding: pagePadding,
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search',
                  prefixIcon: Icon(LucideIcons.search, size: 20, color: AppColors.muted),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: AsyncBody<List<Client>>(
                load: api.list,
                builder: (context, clients, reload) {
                  final shown = clients
                      .where((c) => !c.archived)
                      .where((c) =>
                          _query.isEmpty ||
                          c.name.toLowerCase().contains(_query) ||
                          c.email.toLowerCase().contains(_query) ||
                          c.company.toLowerCase().contains(_query))
                      .toList();
                  return RefreshIndicator(
                    onRefresh: reload,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: shown.isEmpty ? 1 : shown.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        if (shown.isEmpty) {
                          return EmptyState(
                            _query.isEmpty ? 'No clients yet. Tap + to add one.' : 'No clients match "$_query".',
                            icon: LucideIcons.users,
                          );
                        }
                        final c = shown[i];
                        return AppCard(
                          padding: const EdgeInsets.all(14),
                          onTap: () => pushScreen(context, ClientDetailScreen(clientId: c.id)),
                          child: Row(
                            children: [
                              InitialsAvatar(c.name, size: 52),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.name, style: text.titleMedium, overflow: TextOverflow.ellipsis),
                                    Text(c.email,
                                        style: text.bodyMedium?.copyWith(color: AppColors.muted),
                                        overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(money(c.totalBilled, currency),
                                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
