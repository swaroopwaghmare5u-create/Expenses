import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _addUserDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final cubit = context.read<AppCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Profile'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Profile Name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await cubit.repo.saveUser(UserProfile(name: ctrl.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final state = cubit.state;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Zero-Drain Tuning')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PaisaFilledCard(
            color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.45),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '100% Free · Zero Tracking · 0% Background Drain',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                Text(
                  'No paywalls, no Firebase Analytics, no Crashlytics, no Sentry, and no background polling timers. Optimized for 90Hz sAMOLED on Samsung Galaxy F15 5G.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          const PaisaSectionTitle(title: 'Display & Battery', padding: EdgeInsets.fromLTRB(2, 6, 2, 8)),
          DropdownButtonFormField<AppThemeSurfaceMode>(
            value: state.themeMode,
            decoration: const InputDecoration(labelText: 'Theme Surface'),
            items: const [
              DropdownMenuItem(value: AppThemeSurfaceMode.amoledBlack, child: Text('True AMOLED Black (Recommended for F15 5G)')),
              DropdownMenuItem(value: AppThemeSurfaceMode.dark, child: Text('Material 3 Dark')),
              DropdownMenuItem(value: AppThemeSurfaceMode.light, child: Text('Material 3 Light')),
              DropdownMenuItem(value: AppThemeSurfaceMode.system, child: Text('Follow System')),
            ],
            onChanged: (m) {
              if (m != null) cubit.setThemeMode(m);
            },
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            title: const Text('Material You Dynamic Color'),
            value: state.useDynamicColor,
            onChanged: cubit.setUseDynamicColor,
          ),
          SwitchListTile(
            title: const Text('Reduce Motion'),
            subtitle: const Text('Disables extra transitions for instant snappiness'),
            value: state.reduceMotion,
            onChanged: cubit.setReduceMotion,
          ),

          const PaisaSectionTitle(title: 'Security & Alerts', padding: EdgeInsets.fromLTRB(2, 12, 2, 8)),
          SwitchListTile(
            title: const Text('Biometric App Lock'),
            value: state.biometricEnabled,
            onChanged: cubit.setBiometricEnabled,
          ),
          SwitchListTile(
            title: const Text('Budget Pace Alerts'),
            subtitle: const Text('Alert immediately when logging crosses budget threshold'),
            value: state.budgetAlertsEnabled,
            onChanged: cubit.setBudgetAlertsEnabled,
          ),
          SwitchListTile(
            title: const Text('9:00 PM Daily Spending Digest'),
            subtitle: const Text('OS-scheduled local notification (no background service)'),
            value: state.dailyDigestEnabled,
            onChanged: cubit.setDailyDigestEnabled,
          ),

          PaisaSectionTitle(
            title: 'Profiles',
            padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
            trailing: TextButton.icon(
              onPressed: () => _addUserDialog(context),
              icon: const Icon(Icons.person_add_outlined, size: 18),
              label: const Text('Add Profile'),
            ),
          ),
          ...state.users.map((u) => RadioListTile<int>(
                title: Text('${u.name} (${u.currencyCode})'),
                value: u.id!,
                groupValue: state.currentUser?.id,
                onChanged: (id) {
                  if (id != null) cubit.repo.switchUser(id);
                },
              )),
        ],
      ),
    );
  }
}
