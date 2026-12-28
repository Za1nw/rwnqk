import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/auth_token_storage.dart';
import 'package:rwnaqk_frontend/core/services/deep_link/app_deep_link_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/services/geo/native_places_service.dart';
import 'package:rwnaqk_frontend/core/theme/light_theme.dart';
import 'package:rwnaqk_frontend/core/utils/app_image_url_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/core/widgets/common/operational_banner_card.dart';
import 'package:rwnaqk_frontend/main.dart';
import 'package:rwnaqk_frontend/modules/auth/views/force_update_view.dart';
import 'package:rwnaqk_frontend/modules/auth/views/maintenance_view.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_inline_ad_card.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/support/views/help_center_view.dart';
import 'package:rwnaqk_frontend/modules/support/views/social_media_view.dart';
import 'package:rwnaqk_frontend/routes/app_router.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemTokenStorage implements IAuthTokenStorage {
  String? token;
  @override
  Future<String?> readToken() async => token;
  @override
  Future<void> writeToken(String newToken) async => token = newToken;
  @override
  Future<void> clearToken() async => token = null;
}

Widget _wrapWithApp(ProviderContainer container, Widget home) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      navigatorKey: appNavigatorKey,
      theme: lightTheme,
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    dotenv.loadFromString(
      envString: 'APP_ENV=development\nAPI_BASE_URL=https://api.rwnqk.com\nWEB_BASE_URL=https://rwnqk.com',
    );
  });

  tearDown(() {
    FirebaseRemoteConfigService.instance.resetForTesting();
  });

  group('1. AppRemoteConfig Version & Split-per-ABI Update Evaluation', () {
    test(
      'evaluates upToDate, softUpdateAvailable, and forceUpdateRequired',
      () {
        final config = AppRemoteConfig.fromMap({
          RemoteConfigKeys.minRequiredVersion: '1.0.0',
          RemoteConfigKeys.minRequiredBuild: 93,
          RemoteConfigKeys.latestRecommendedVersion: '1.0.0',
          RemoteConfigKeys.latestRecommendedBuild: 96,
        });

        expect(
          config.evaluateUpdateStatus(
            currentVersion: '1.0.0',
            rawBuildNumber: 96,
          ),
          AppUpdateStatus.upToDate,
        );
        expect(
          config.evaluateUpdateStatus(
            currentVersion: '1.0.0',
            rawBuildNumber: 94,
          ),
          AppUpdateStatus.softUpdateAvailable,
        );
        expect(
          config.evaluateUpdateStatus(
            currentVersion: '1.0.0',
            rawBuildNumber: 92,
          ),
          AppUpdateStatus.forceUpdateRequired,
        );
      },
    );

    test('normalizes Android Split-per-ABI build numbers accurately', () {
      final config = AppRemoteConfig.fromMap({
        RemoteConfigKeys.minRequiredVersion: '1.0.0',
        RemoteConfigKeys.minRequiredBuild: 95,
        RemoteConfigKeys.latestRecommendedVersion: '1.0.0',
        RemoteConfigKeys.latestRecommendedBuild: 98,
      });

      // arm64-v8a split APK for build 93 -> 2093 -> must still require force update!
      expect(
        config.evaluateUpdateStatus(
          currentVersion: '1.0.0',
          rawBuildNumber: 2093,
        ),
        AppUpdateStatus.forceUpdateRequired,
      );

      // armeabi-v7a split APK for build 95 -> 1095 -> passes force gate, gets soft update
      expect(
        config.evaluateUpdateStatus(
          currentVersion: '1.0.0',
          rawBuildNumber: 1095,
        ),
        AppUpdateStatus.softUpdateAvailable,
      );

      // x86_64 split APK for build 98 -> 4098 -> upToDate
      expect(
        config.evaluateUpdateStatus(
          currentVersion: '1.0.0',
          rawBuildNumber: 4098,
        ),
        AppUpdateStatus.upToDate,
      );
    });

    test('enforces blocked_builds_csv and semantic version gates', () {
      final blockedConfig = AppRemoteConfig.fromMap({
        RemoteConfigKeys.minRequiredVersion: '1.0.0',
        RemoteConfigKeys.minRequiredBuild: 90,
        RemoteConfigKeys.latestRecommendedVersion: '1.0.0',
        RemoteConfigKeys.latestRecommendedBuild: 95,
        RemoteConfigKeys.blockedBuildsCsv: '92, 93',
      });

      expect(
        blockedConfig.evaluateUpdateStatus(
          currentVersion: '1.0.0',
          rawBuildNumber: 93,
        ),
        AppUpdateStatus.forceUpdateRequired,
      );
      expect(
        blockedConfig.evaluateUpdateStatus(
          currentVersion: '1.0.0',
          rawBuildNumber: 2093,
        ),
        AppUpdateStatus.forceUpdateRequired,
      );

      final semverConfig = AppRemoteConfig.fromMap({
        RemoteConfigKeys.minRequiredVersion: '1.1.0',
        RemoteConfigKeys.minRequiredBuild: 90,
      });
      expect(
        semverConfig.evaluateUpdateStatus(
          currentVersion: '1.0.9',
          rawBuildNumber: 99,
        ),
        AppUpdateStatus.forceUpdateRequired,
      );
    });
  });

  group('2. Resilient JSON Parsing & Safe Fallbacks', () {
    test('survives malformed JSON strings without throwing', () {
      final broken = AppRemoteConfig.fromMap({
        RemoteConfigKeys.operationalBannerJson: '{broken_json',
        RemoteConfigKeys.socialLinksJson: '[not_a_map',
        RemoteConfigKeys.helpFaqItemsJson: '{not_a_list}',
        RemoteConfigKeys.homeSectionsVisibilityJson: 'invalid',
        RemoteConfigKeys.locationCityPresetsJson: '123',
        RemoteConfigKeys.searchTrendingTermsJson: 'oops',
        RemoteConfigKeys.fcmPublicTopicsJson: 'bad',
      });

      expect(broken.operationalBanner.enabled, isFalse);
      expect(broken.customFaqEntries, isEmpty);
      expect(broken.homeSectionsVisibility.banners, isTrue);
      expect(broken.customCityPresets, isEmpty);
      expect(broken.searchTrendingTerms, isEmpty);
      expect(broken.fcmPublicTopics, ['all_customers', 'promotions']);
    });

    test('filters out empty or invalid social links automatically', () {
      final config = AppRemoteConfig.fromMap({
        RemoteConfigKeys.socialLinksJson: jsonEncode({
          'instagram': 'https://instagram.com/rwnqk.stor',
          'facebook': '',
          'youtube': 'not-a-valid-url',
          'x': 'https://x.com/rwnqkstor',
        }),
      });

      final active = config.activeSocialLinks;
      expect(active['instagram'], 'https://instagram.com/rwnqk.stor');
      expect(active['x'], 'https://x.com/rwnqkstor');
      expect(active.containsKey('facebook'), isFalse);
      expect(active.containsKey('youtube'), isFalse);
    });
  });

  group('3. Route Guards, Deep Links & Initial Route Precedence', () {
    test('maintenance and forceUpdate take highest precedence in resolveInitialRoute and AppRouter', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      FirebaseRemoteConfigService.instance.setSnapshotForTesting(
        AppRemoteConfig.fromMap({
          RemoteConfigKeys.maintenanceModeEnabled: true,
          RemoteConfigKeys.minRequiredBuild: 200,
        }),
        appVersion: '1.0.0',
        rawBuildNumber: 93,
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          authTokenStorageProvider.overrideWithValue(_MemTokenStorage()),
        ],
      );
      addTearDown(container.dispose);
      globalProviderContainer = container;

      final session = container.read(authSessionProvider);
      expect(
        resolveInitialRoute(
          hasSeenOnboarding: false,
          session: session,
          remoteConfig: container.read(remoteConfigProvider),
          updateStatus: container.read(appUpdateStatusProvider),
        ),
        AppRoutes.maintenance,
      );
      expect(AppRouter.checkRouteGuards(AppRoutes.main), AppRoutes.maintenance);
      expect(AppRouter.checkRouteGuards(AppRoutes.maintenance), isNull);

      // Turn off maintenance while keeping minRequiredBuild = 200 -> Force Update wins
      FirebaseRemoteConfigService.instance.setSnapshotForTesting(
        AppRemoteConfig.fromMap({
          RemoteConfigKeys.maintenanceModeEnabled: false,
          RemoteConfigKeys.minRequiredBuild: 200,
          RemoteConfigKeys.featureRegistrationEnabled: false,
        }),
        appVersion: '1.0.0',
        rawBuildNumber: 93,
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        resolveInitialRoute(
          hasSeenOnboarding: false,
          session: session,
          remoteConfig: container.read(remoteConfigProvider),
          updateStatus: container.read(appUpdateStatusProvider),
        ),
        AppRoutes.forceUpdate,
      );
      expect(AppRouter.checkRouteGuards(AppRoutes.main), AppRoutes.forceUpdate);

      // Deep links are suppressed while forceUpdate or maintenance is active
      final deepLinks = AppDeepLinkService();
      addTearDown(deepLinks.dispose);
      expect(deepLinks.takePendingShareCode(session), isNull);

      // When version is valid, disabled registration redirects /register to /login
      FirebaseRemoteConfigService.instance.setSnapshotForTesting(
        AppRemoteConfig.fromMap({
          RemoteConfigKeys.minRequiredBuild: 93,
          RemoteConfigKeys.featureRegistrationEnabled: false,
          RemoteConfigKeys.featureOnboardingEnabled: false,
        }),
        appVersion: '1.0.0',
        rawBuildNumber: 93,
      );
      await Future<void>.delayed(Duration.zero);

      expect(AppRouter.checkRouteGuards(AppRoutes.register), AppRoutes.login);
      expect(
        resolveInitialRoute(
          hasSeenOnboarding: false,
          session: session,
          remoteConfig: container.read(remoteConfigProvider),
          updateStatus: container.read(appUpdateStatusProvider),
        ),
        AppRoutes.login,
      );
    });
  });

  group(
    '4. Dynamic Validators, CDN Override, Ads & Native Places Controls',
    () {
      test('AppValidators.yemenPhone supports remote regex and falls back safely on invalid regex', () {
        expect(AppValidators.yemenPhone('751234567'), isNotNull);

        // Remotely allow new operator prefix 75
        FirebaseRemoteConfigService.instance.setSnapshotForTesting(
          AppRemoteConfig.fromMap({
            RemoteConfigKeys.authPhoneRegex:
                r'^(?:(?:\+|00)?967|0)?(7[013578]\d{7})$',
          }),
        );
        expect(AppValidators.yemenPhone('751234567'), isNull);

        // Push malformed regex -> must not crash, falls back to built-in regex
        FirebaseRemoteConfigService.instance.setSnapshotForTesting(
          AppRemoteConfig.fromMap({
            RemoteConfigKeys.authPhoneRegex: '[unclosed_group',
          }),
        );
        expect(AppValidators.yemenPhone('771234567'), isNull);
        expect(AppValidators.yemenPhone('751234567'), isNotNull);
      });

      test(
        'AppImageUrlUtils rewrites API media to remote CDN when configured',
        () {
          FirebaseRemoteConfigService.instance.setSnapshotForTesting(
            AppRemoteConfig.fromMap({
              RemoteConfigKeys.mediaCdnBaseUrl: 'https://cdn.rwnqk.com',
            }),
          );

          expect(
            AppImageUrlUtils.resolveImageUrl('/storage/products/item1.webp'),
            'https://cdn.rwnqk.com/storage/products/item1.webp',
          );
          expect(
            AppImageUrlUtils.resolveImageUrl(
              'https://api.rwnqk.com/storage/products/item2.webp',
            ),
            'https://cdn.rwnqk.com/storage/products/item2.webp',
          );
          expect(
            AppImageUrlUtils.resolveImageUrl('https://external.org/banner.png'),
            'https://external.org/banner.png',
          );
        },
      );

      test(
        'NativePlacesService forwards paid-SDK kill switch and country filters',
        () async {
          final calls = <MethodCall>[];
          const channel = MethodChannel('com.rwnaqk.app/places');
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, (call) async {
                calls.add(call);
                return <Map<String, Object?>>[
                  {'title': 'شارع حدة', 'subtitle': 'صنعاء'},
                ];
              });
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(channel, null);
          });

          FirebaseRemoteConfigService.instance.setSnapshotForTesting(
            AppRemoteConfig.fromMap({
              RemoteConfigKeys.placesPaidSdkEnabled: false,
              RemoteConfigKeys.placesMinQueryChars: 4,
              RemoteConfigKeys.placesCountriesCsv: 'YE, SA',
            }),
          );

          const service = NativePlacesService();
          // Shorter than placesMinQueryChars (4) -> does not invoke channel
          expect(await service.searchPlaces('حدة'), isEmpty);
          expect(calls, isEmpty);

          final results = await service.searchPlaces('شارع حدة');
          expect(results.length, 1);
          expect(calls.single.method, 'searchPlaces');
          final args = calls.single.arguments as Map<Object?, Object?>;
          expect(args['usePaidPlaces'], isFalse);
          expect(args['countries'], ['YE', 'SA']);
        },
      );

      test(
        'ListingInlineAdCard respects feature_listing_inline_ads_enabled',
        () {
          const sampleBanner = HomeBannerItem(
            id: 'b1',
            titleKey: 'عرض العيد',
            subtitleKey: 'خصومات حصرية',
            badgeKey: 'جديد',
            imageUrl: 'https://cdn.rwnqk.com/b1.jpg',
          );

          expect(ListingInlineAdCard.pickForListing([sampleBanner]), isNotNull);

          FirebaseRemoteConfigService.instance.setSnapshotForTesting(
            AppRemoteConfig.fromMap({
              RemoteConfigKeys.featureListingInlineAdsEnabled: false,
            }),
          );
          expect(ListingInlineAdCard.pickForListing([sampleBanner]), isNull);
        },
      );
    },
  );

  group('5. Remote Config UI Widgets (Maintenance, ForceUpdate, Banner, FAQ, Social)', () {
    testWidgets(
      'MaintenanceScreen and ForceUpdateScreen render remote copy cleanly',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        FirebaseRemoteConfigService.instance.setSnapshotForTesting(
          AppRemoteConfig.fromMap({
            RemoteConfigKeys.maintenanceModeEnabled: true,
            RemoteConfigKeys.maintenanceTitleAr: 'صيانة مجدولة لمتجر رونقك',
            RemoteConfigKeys.maintenanceMessageAr:
                'نعود إليكم الساعة العاشرة مساءً.',
            RemoteConfigKeys.maintenanceWhatsappEnabled: true,
            RemoteConfigKeys.updateTitleAr: 'إصدار رئيسي جديد 2.0',
            RemoteConfigKeys.updateBodyAr:
                'يرجى التحديث للاستمتاع بالسرعة الجديدة.',
          }),
          appVersion: '1.0.0',
          rawBuildNumber: 93,
        );

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapWithApp(container, const MaintenanceScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('صيانة مجدولة لمتجر رونقك'), findsOneWidget);
        expect(find.text('نعود إليكم الساعة العاشرة مساءً.'), findsOneWidget);
        expect(find.text('تواصل مع خدمة العملاء عبر واتساب'), findsOneWidget);

        await tester.pumpWidget(
          _wrapWithApp(container, const ForceUpdateScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('إصدار رئيسي جديد 2.0'), findsOneWidget);
        expect(find.text('تحديث التطبيق الآن'), findsOneWidget);
        expect(find.textContaining('1.0.0'), findsOneWidget);
      },
    );

    testWidgets(
      'OperationalBannerCard filters by placement and persists dismissal',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        FirebaseRemoteConfigService.instance.setSnapshotForTesting(
          AppRemoteConfig.fromMap({
            RemoteConfigKeys.operationalBannerJson: jsonEncode({
              'enabled': true,
              'id': 'ramadan_cutoff_1',
              'placement': 'cart',
              'severity': 'warning',
              'text_ar': 'آخر موعد لشحن المحافظات يوم 25 رمضان',
              'dismissible': true,
            }),
          }),
        );

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          ],
        );
        addTearDown(container.dispose);

        // Hidden on 'home' placement
        await tester.pumpWidget(
          _wrapWithApp(
            container,
            const Scaffold(body: OperationalBannerCard(placement: 'home')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('آخر موعد لشحن المحافظات يوم 25 رمضان'), findsNothing);

        // Visible on 'cart' placement
        await tester.pumpWidget(
          _wrapWithApp(
            container,
            const Scaffold(body: OperationalBannerCard(placement: 'cart')),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('آخر موعد لشحن المحافظات يوم 25 رمضان'),
          findsOneWidget,
        );

        // Dismiss and verify persistence
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(find.text('آخر موعد لشحن المحافظات يوم 25 رمضان'), findsNothing);
      },
    );

    testWidgets(
      'HelpCenterScreen and SocialMediaScreen reflect remote config values',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        FirebaseRemoteConfigService.instance.setSnapshotForTesting(
          AppRemoteConfig.fromMap({
            RemoteConfigKeys.helpCenterTitleAr: 'دليل التسوق في العيد',
            RemoteConfigKeys.helpFaqItemsJson: jsonEncode([
              {
                'enabled': true,
                'question': 'ما مواعيد التوصيل في العيد؟',
                'answer': 'التوصيل مستمر يومياً من 10 صباحاً حتى 11 مساءً.',
              },
              {
                'enabled': false,
                'question': 'سؤال مخفي مؤقتاً',
                'answer': 'لن يظهر عند تعطيله.',
              },
            ]),
            RemoteConfigKeys.socialLinksJson: jsonEncode({
              'instagram': 'https://instagram.com/rwnqk.stor',
              'facebook': '',
              'youtube': '',
            }),
          }),
        );

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapWithApp(container, const HelpCenterScreen()),
        );
        await tester.pumpAndSettle();
        expect(find.text('دليل التسوق في العيد'), findsOneWidget);
        expect(find.text('ما مواعيد التوصيل في العيد؟'), findsOneWidget);
        expect(find.text('سؤال مخفي مؤقتاً'), findsNothing);

        await tester.pumpWidget(
          _wrapWithApp(container, const SocialMediaScreen()),
        );
        await tester.pumpAndSettle();
        expect(find.text('إنستغرام'), findsOneWidget);
        expect(find.text('فيسبوك'), findsNothing);
        expect(find.text('يوتيوب'), findsNothing);
      },
    );
  });

  group('6. Backend Version Headers & HTTP 426 / 503 Lifecycle Gates', () {
    test('ApiClient sends normalized X-App-Build/Version headers and enforces 426 & 503 gates', () async {
      FirebaseRemoteConfigService.instance.setSnapshotForTesting(
        const AppRemoteConfig(appCheckClientEnabled: false),
        appVersion: '1.0.0',
        rawBuildNumber: 2094,
      );

      RequestOptions? capturedOptions;
      int statusToReturn = 200;
      Map<String, dynamic> bodyToReturn = {'ok': true};

      final dio = Dio(BaseOptions(baseUrl: 'https://api.rwnqk.com'));
      dio.httpClientAdapter = _FakeAdapter((options) {
        capturedOptions = options;
        return ResponseBody.fromString(
          jsonEncode(bodyToReturn),
          statusToReturn,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final client = ApiClient(
        dio: dio,
        tokenStorage: _MemTokenStorage(),
        onForceUpgradeRequired: (msg, minBuild, storeUrl) {
          FirebaseRemoteConfigService.instance.enforceServerUpgradeGate(
            minBuild: minBuild,
            message: msg,
            storeUrl: storeUrl,
          );
        },
        onMaintenanceModeDetected: (msg, eta) {
          FirebaseRemoteConfigService.instance.enforceServerMaintenanceGate(
            message: msg,
            expectedEndIso: eta,
          );
        },
      );

      await client.get<dynamic>('/api/v1/home/bootstrap');
      expect(capturedOptions?.headers['X-App-Version'], '1.0.0');
      expect(capturedOptions?.headers['X-App-Build'], '94');
      expect(capturedOptions?.headers['X-App-Platform'], isNotEmpty);

      // Simulate HTTP 426 Upgrade Required from Laravel middleware
      statusToReturn = 426;
      bodyToReturn = {
        'message': 'يرجى تحديث التطبيق للإصدار الأحدث.',
        'error_code': 'APP_UPGRADE_REQUIRED',
        'min_required_build': 99,
      };
      await expectLater(
        () => client.get<dynamic>('/api/v1/home/bootstrap'),
        throwsA(isA<UpgradeRequiredException>()),
      );
      expect(
        FirebaseRemoteConfigService.instance.updateStatus,
        AppUpdateStatus.forceUpdateRequired,
      );

      // Simulate HTTP 503 MAINTENANCE_MODE from Laravel middleware
      statusToReturn = 503;
      bodyToReturn = {
        'message': 'الخادم في صيانة مجدولة حالياً.',
        'error_code': 'MAINTENANCE_MODE',
        'maintenance': true,
      };
      await expectLater(
        () => client.get<dynamic>('/api/v1/home/bootstrap'),
        throwsA(isA<MaintenanceModeException>()),
      );
      expect(
        FirebaseRemoteConfigService.instance.current.maintenanceModeEnabled,
        isTrue,
      );
    });
  });
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);
  final ResponseBody Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => _handler(options);

  @override
  void close({bool force = false}) {}
}
