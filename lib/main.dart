import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/notifications/services/fcm_notification_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_env.dart';
import 'core/constants/local_storage_keys.dart';
import 'core/di/core_providers.dart';
import 'core/localization/app_localizations.dart';
import 'core/network/api_warm_connection.dart';
import 'core/routing/app_nav.dart';
import 'core/services/auth/models/auth_session_state.dart';
import 'core/services/cache/app_image_storage_service.dart';
import 'core/services/deep_link/app_deep_link_service.dart';
import 'core/services/firebase/app_firebase_service.dart';
import 'core/services/firebase/firebase_analytics_service.dart';
import 'core/services/firebase/firebase_messaging_service.dart';
import 'core/services/firebase/firebase_providers.dart';
import 'core/theme/dark_theme.dart';
import 'core/theme/light_theme.dart';
import 'core/widgets/app_startup.dart';
import 'modules/auth/views/force_update_view.dart';
import 'modules/customer/providers/customer_profile_providers.dart';
import 'modules/home/providers/home_providers.dart';
import 'routes/app_router.dart';
import 'routes/app_routes.dart';

Future<void> main() async {
  final startupClock = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  // Start DNS/TCP/TLS before the first splash frame. Firebase and credentials
  // still follow the normal startup path, including its retry UI.
  var firstAttempt = true;
  final earlyConnection = AsyncValue.guard(_prepareConnection);

  // ضبط سياسة كاش الذاكرة (RAM) لمحرك فلاتر لحماية الأجهزة الضعيفة من استهلاك الذاكرة
  AppImageStorageService.instance.configureImageMemoryCache();
  _configureGlobalErrorHandlers();
  runApp(
    AppStartup(
      initialize: () async {
        final useEarly = firstAttempt;
        firstAttempt = false;
        final warm = useEarly
            ? (await earlyConnection).requireValue
            : await _prepareConnection();
        final app = await _initializeApplication(warm);
        if (kDebugMode && useEarly) {
          debugPrint(
            '[Startup] sessionReadyMs: ${startupClock.elapsedMilliseconds}',
          );
        }
        return app;
      },
      onReady: _onAppStartupReady,
    ),
  );
}

Future<ApiWarmConnection?> _prepareConnection() async {
  await dotenv.load(fileName: '.env');
  var customHttp2Enabled = true;
  try {
    final prefs = await SharedPreferences.getInstance();
    customHttp2Enabled =
        prefs.getBool(LocalStorageKeys.remoteCustomHttp2Enabled) ?? true;
  } catch (_) {}
  return !kIsWeb &&
          Platform.isAndroid &&
          !AppEnv.enableMockData &&
          customHttp2Enabled
      ? ApiWarmConnection.start(Uri.parse(AppEnv.apiBaseUrl))
      : null;
}

Future<Widget> _initializeApplication(ApiWarmConnection? warm) async {
  try {
    return await _initializeSession(warm);
  } catch (_) {
    warm?.dispose();
    rethrow;
  }
}

Future<Widget> _initializeSession(ApiWarmConnection? warm) async {
  final (_, prefs) = await (
    AppFirebaseService.initialize(),
    SharedPreferences.getInstance(),
  ).wait;
  // The service records the original failure. Do not enter the app with
  // incomplete Firebase/Core or App Check initialization.
  if (!AppFirebaseService.isInitialized) {
    throw StateError('Required Firebase initialization did not complete.');
  }

  final hasSeenOnboarding =
      prefs.getBool(LocalStorageKeys.onboardingSeen) ?? false;

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesInstanceProvider.overrideWithValue(prefs),
      startupConnectionProvider.overrideWith((ref) {
        if (warm != null) ref.onDispose(warm.dispose);
        return warm;
      }),
    ],
  );
  try {
    final remoteConfig = container.read(remoteConfigProvider);
    final updateStatus = container.read(appUpdateStatusProvider);
    final isBlockedByGate =
        remoteConfig.maintenanceModeEnabled ||
        updateStatus == AppUpdateStatus.forceUpdateRequired;

    container.read(authSessionProvider.notifier).beginInitialization();
    final deepLinks = container.read(appDeepLinkServiceProvider);
    await Future.wait<void>([
      if (!isBlockedByGate &&
          (hasSeenOnboarding || !remoteConfig.featureOnboardingEnabled))
        container.read(authSessionProvider.notifier).bootstrapSession(),
      deepLinks.captureInitialLink(),
    ]);
    final session = container.read(authSessionProvider);
    final initialRoute = resolveInitialRoute(
      hasSeenOnboarding: hasSeenOnboarding,
      session: session,
      remoteConfig: remoteConfig,
      updateStatus: updateStatus,
    );
    final initialShareCode = isBlockedByGate
        ? null
        : deepLinks.takePendingShareCode(session);
    // Start the same non-auto-disposed provider that Home watches, so the
    // splash transition and first layout overlap cache loading/revalidation.
    if (initialRoute == AppRoutes.main && initialShareCode == null) {
      container.read(homeContentProvider);
    }
    globalProviderContainer = container;
    return UncontrolledProviderScope(
      container: container,
      child: NotificationLifecycle(
        child: MyApp(
          initialRoute: initialRoute,
          initialShareCode: initialShareCode,
        ),
      ),
    );
  } catch (error) {
    // A retry must never retain providers from a failed startup attempt.
    container.dispose();
    rethrow;
  }
}

void _configureGlobalErrorHandlers() {
  final previousFlutterOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    previousFlutterOnError?.call(details);
    if (Firebase.apps.isNotEmpty) {
      unawaited(FirebaseCrashlytics.instance.recordFlutterFatalError(details));
    }
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    if (Firebase.apps.isNotEmpty) {
      unawaited(
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
      );
    }
    return true;
  };
}

void _onAppStartupReady() {
  final config = globalProviderContainer.read(remoteConfigProvider);
  if (config.fcmAutoPromptOnStartup && !config.maintenanceModeEnabled) {
    _scheduleFirstLaunchNotificationPermissionRequest();
  }
  _scheduleDeepLinkHandling(globalProviderContainer);
  _scheduleSoftUpdatePrompt(globalProviderContainer);
}

void _scheduleSoftUpdatePrompt(ProviderContainer container) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 1200), () async {
        final lifecycleState = WidgetsBinding.instance.lifecycleState;
        if (lifecycleState != null &&
            lifecycleState != AppLifecycleState.resumed) {
          return;
        }
        await SoftUpdateSheet.maybeShow(container);
      }),
    );
  });
}

void _scheduleDeepLinkHandling(ProviderContainer container) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final deepLinks = container.read(appDeepLinkServiceProvider);
    deepLinks.startListening(
      readSession: () => container.read(authSessionProvider),
    );
    deepLinks.consumePendingNavigation(container.read(authSessionProvider));
  });
}

void _scheduleFirstLaunchNotificationPermissionRequest() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // انتظر ظهور أول إطار واستقرار الواجهة قبل عرض نافذة النظام.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 800), () async {
        final lifecycleState = WidgetsBinding.instance.lifecycleState;
        if (lifecycleState != null &&
            lifecycleState != AppLifecycleState.resumed) {
          return;
        }

        await FirebaseMessagingService.instance
            .requestNotificationPermissionOnFirstLaunch();
        globalProviderContainer.invalidate(notificationPermissionProvider);
      }),
    );
  });
}

/// تحديد الشاشة الأولى للتطبيق انطلاقاً من بوابات Remote Config وحالة المصادقة المركزية المحسومة
String resolveInitialRoute({
  required bool hasSeenOnboarding,
  required AuthSessionState session,
  AppRemoteConfig? remoteConfig,
  AppUpdateStatus updateStatus = AppUpdateStatus.upToDate,
}) {
  if (remoteConfig?.maintenanceModeEnabled == true) {
    return AppRoutes.maintenance;
  }

  if (updateStatus == AppUpdateStatus.forceUpdateRequired) {
    return AppRoutes.forceUpdate;
  }

  final onboardingEnabled = remoteConfig?.featureOnboardingEnabled ?? true;
  if (!hasSeenOnboarding && onboardingEnabled) {
    return AppRoutes.onboarding;
  }

  switch (session.status) {
    case AuthSessionStatus.authenticated:
    case AuthSessionStatus.guest:
      return AppRoutes.main;
    case AuthSessionStatus.emailVerificationRequired:
      return AppRoutes.emailVerify;
    case AuthSessionStatus.twoFactorChallengeRequired:
      return AppRoutes.twoFactorChallenge;
    case AuthSessionStatus.banned:
      return AppRoutes.banned;
    case AuthSessionStatus.serverError:
      return AppRoutes.networkError;
    case AuthSessionStatus.appCheckFailed:
      return AppRoutes.appCheckError;
    case AuthSessionStatus.initializing:
    case AuthSessionStatus.authenticating:
    case AuthSessionStatus.unauthenticated:
      return AppRoutes.login;
  }
}

class MyApp extends ConsumerWidget {
  const MyApp({
    super.key,
    this.initialRoute = AppRoutes.onboarding,
    this.initialShareCode,
  });

  final String initialRoute;
  final String? initialShareCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider);
    final locale = ref.watch(appLocaleProvider);

    ref.listen<AppRemoteConfig>(remoteConfigProvider, (previous, next) {
      if (next.maintenanceModeEnabled &&
          AppNav.currentRoute != AppRoutes.maintenance) {
        if (appNavigatorKey.currentState != null) {
          AppNav.offAllNamed(AppRoutes.maintenance);
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            AppNav.offAllNamed(AppRoutes.maintenance);
          });
          WidgetsBinding.instance.ensureVisualUpdate();
        }
        return;
      }
      final status = ref.read(appUpdateStatusProvider);
      if (!next.maintenanceModeEnabled &&
          status == AppUpdateStatus.forceUpdateRequired &&
          AppNav.currentRoute != AppRoutes.forceUpdate) {
        if (appNavigatorKey.currentState != null) {
          AppNav.offAllNamed(AppRoutes.forceUpdate);
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            AppNav.offAllNamed(AppRoutes.forceUpdate);
          });
          WidgetsBinding.instance.ensureVisualUpdate();
        }
      }
    });

    return MaterialApp(
      navigatorKey: appNavigatorKey,
      scaffoldMessengerKey: appScaffoldMessengerKey,
      title: AppEnv.appName,
      debugShowCheckedModeBanner: false,
      initialRoute: initialRoute,
      onGenerateInitialRoutes: initialShareCode == null
          ? null
          : (String _) {
              final baseRoute = AppRouter.onGenerateRoute(
                RouteSettings(name: initialRoute),
              );
              final productRoute = AppRouter.onGenerateRoute(
                RouteSettings(
                  name: AppRoutes.product,
                  arguments: initialShareCode,
                ),
              );
              return [?baseRoute, ?productRoute];
            },
      navigatorObservers: [
        FirebaseAnalyticsService.instance.observer,
        AppNav.routeObserver,
      ],
      onGenerateRoute: AppRouter.onGenerateRoute,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
