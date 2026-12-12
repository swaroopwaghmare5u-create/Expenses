import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:local_auth/local_auth.dart';
import 'package:paisa_lite/config/app_router.dart';
import 'package:paisa_lite/core/di/service_locator.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/services/notification_service.dart';
import 'package:paisa_lite/features/finance/domain/repositories/finance_repository.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupServiceLocator();
  runApp(const PaisaLiteRoot());
}

class PaisaLiteRoot extends StatefulWidget {
  const PaisaLiteRoot({super.key});

  @override
  State<PaisaLiteRoot> createState() => _PaisaLiteRootState();
}

class _PaisaLiteRootState extends State<PaisaLiteRoot> {
  static const MethodChannel _captureChannel = MethodChannel('com.paisa.lite/sms_capture');
  late final AppCubit _cubit;
  bool _unlocked = false;
  bool _checkedBio = false;

  @override
  void initState() {
    super.initState();
    _cubit = AppCubit(
      repo: getIt<FinanceRepository>(),
      notifications: getIt<NotificationService>(),
    );
    _captureChannel.setMethodCallHandler((call) async {
      if (call.method == 'onBankAlert') {
        final String? text = call.arguments as String?;
        if (text != null && text.isNotEmpty) {
          await _cubit.ingestRawAlert(text, DraftSource.notification);
        }
      }
      return null;
    });
    _checkBiometricGate();
  }

  Future<void> _checkBiometricGate() async {
    final String? enabled = await getIt<FinanceRepository>().getSetting('biometric_enabled');
    if (enabled != 'true') {
      if (mounted) setState(() => _unlocked = _checkedBio = true);
      return;
    }
    try {
      final auth = LocalAuthentication();
      final ok = await auth.authenticate(
        localizedReason: 'Unlock Paisa Lite',
        options: const AuthenticationOptions(stickyAuth: true),
      );
      if (mounted) {
        setState(() {
          _unlocked = ok;
          _checkedBio = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _unlocked = _checkedBio = true);
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocBuilder<AppCubit, AppState>(
        builder: (context, state) {
          return DynamicColorBuilder(
            builder: (lightDynamic, darkDynamic) {
              final seed = Color(state.seedColorValue);
              return MaterialApp.router(
                title: 'Paisa Lite',
                debugShowCheckedModeBanner: false,
                themeMode: _cubit.materialThemeMode,
                theme: PaisaTheme.light(
                  dynamicScheme: state.useDynamicColor ? lightDynamic : null,
                  seedColor: seed,
                ),
                darkTheme: PaisaTheme.dark(
                  dynamicScheme: state.useDynamicColor ? darkDynamic : null,
                  seedColor: seed,
                  amoledBlack: _cubit.isAmoled,
                ),
                routerConfig: appRouter,
                builder: (context, child) {
                  if (_checkedBio && !_unlocked) {
                    return Scaffold(
                      body: Center(
                        child: FilledButton.icon(
                          onPressed: _checkBiometricGate,
                          icon: const Icon(Icons.fingerprint_rounded),
                          label: const Text('Unlock Paisa Lite'),
                        ),
                      ),
                    );
                  }
                  return child ?? const SizedBox.shrink();
                },
              );
            },
          );
        },
      ),
    );
  }
}
