import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class ToolsHubTab extends StatelessWidget {
  const ToolsHubTab({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppCubit>().state;
    final List<_ToolEntry> tools = [
      _ToolEntry(
        title: 'Accounts & Cards',
        subtitle: '${state.accounts.length} accounts · Credit utilization & reconcile',
        icon: Icons.account_balance_rounded,
        route: '/accounts',
      ),
      _ToolEntry(
        title: 'Draft Inbox & Rules',
        subtitle: '${state.pendingDrafts.length} pending · ${state.rules.length} smart rules',
        icon: Icons.bolt_rounded,
        route: '/drafts',
      ),
      _ToolEntry(
        title: 'Splits & Who Owes Whom',
        subtitle: '${state.personBalances.length} open balances · Bills & Loans',
        icon: Icons.groups_rounded,
        route: '/splits-people',
      ),
      const _ToolEntry(
        title: 'Analytics & PDF Reports',
        subtitle: 'Isolate-fast charts, category split & PDF export',
        icon: Icons.insights_rounded,
        route: '/analytics',
      ),
      const _ToolEntry(
        title: 'Backup & Smart CSV',
        subtitle: 'Encrypted JSON backup & bank CSV column mapper',
        icon: Icons.shield_outlined,
        route: '/backup',
      ),
      const _ToolEntry(
        title: 'Settings & AMOLED',
        subtitle: 'True black theme, profiles, biometrics & 0-tracking',
        icon: Icons.tune_rounded,
        route: '/settings',
      ),
    ];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          const PaisaSectionTitle(
            title: 'All Tools (100% Free & Offline-First)',
            padding: EdgeInsets.fromLTRB(2, 4, 2, 12),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tools.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.08,
            ),
            itemBuilder: (context, idx) {
              final item = tools[idx];
              return PaisaFilledCard(
                onTap: () => context.push(item.route),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.7),
                      child: Icon(item.icon, color: Theme.of(context).colorScheme.primary),
                    ),
                    const Spacer(),
                    Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ToolEntry {
  const _ToolEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}
