import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dekatin_mobile/app.dart';
import 'package:dekatin_mobile/core/network/token_storage.dart';
import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/update/app_update_models.dart';
import 'package:dekatin_mobile/core/widgets/app_update_dialog.dart';
import 'package:dekatin_mobile/core/widgets/radar_hud_widgets.dart';
import 'package:dekatin_mobile/data/models/extra_models.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';
import 'package:dekatin_mobile/features/auth/forgot_password_screen.dart';
import 'package:dekatin_mobile/features/auth/login_screen.dart';
import 'package:dekatin_mobile/features/auth/onboarding_live_map_showcase.dart';
import 'package:dekatin_mobile/features/auth/onboarding_radar_map.dart';
import 'package:dekatin_mobile/features/auth/onboarding_screen.dart';
import 'package:dekatin_mobile/features/auth/register_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_home_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_shell.dart';
import 'package:dekatin_mobile/features/vendor/vendor_shell.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';
import 'package:dekatin_mobile/providers/forgot_password_provider.dart';

Future<TokenStorage> _fakeStorage() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return TokenStorage(prefs);
}

void main() {
  testWidgets('Onboarding displays 3 PRD slides and advances', (tester) async {
    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const OnboardingScreen(),
        ),
      ),
    );

    expect(find.text('Temukan pedagang di sekitarmu.'), findsOneWidget);
    expect(find.text('RADAR KELILING'), findsOneWidget);
    expect(find.text('Geser untuk lanjut'), findsOneWidget);
    expect(find.byType(OnboardingRadarMap), findsOneWidget);

    await tester.drag(find.byType(OnboardingScreen), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Pantau lokasinya langsung di peta.'), findsOneWidget);
    expect(find.text('POSISI REAL-TIME'), findsOneWidget);
    expect(find.byType(OnboardingRadarMap), findsNothing);

    await tester.drag(find.byType(OnboardingScreen), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Minta pedagang tunggu di titik temu.'), findsOneWidget);
    expect(find.text('TUNGGU DI SINI'), findsOneWidget);
    expect(find.text('Mulai Cari Pedagang'), findsOneWidget);
    expect(find.text('Permintaan tunggu'), findsOneWidget);
    expect(find.text('Pedagang bersedia menunggu'), findsOneWidget);
  });

  testWidgets(
    'Onboarding curtain reveals incoming slide over the previous one',
    (tester) async {
      final storage = await _fakeStorage();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [tokenStorageProvider.overrideWithValue(storage)],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const OnboardingScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      const revealKey = ValueKey('onboarding-curtain-reveal');
      expect(find.byKey(revealKey), findsNothing);

      // Forward drag: slide 2 is revealed on top of slide 1.
      final forward = await tester.startGesture(
        tester.getCenter(find.byType(OnboardingScreen)),
      );
      await forward.moveBy(const Offset(-180, 0));
      await tester.pump();
      expect(find.byKey(revealKey), findsOneWidget);
      expect(find.text('Temukan pedagang di sekitarmu.'), findsOneWidget);
      expect(find.text('Pantau lokasinya langsung di peta.'), findsOneWidget);

      await forward.up();
      await tester.pumpAndSettle();
      expect(find.byKey(revealKey), findsNothing);
      expect(find.text('Temukan pedagang di sekitarmu.'), findsNothing);
      expect(find.text('Pantau lokasinya langsung di peta.'), findsOneWidget);

      // Reverse swipe: slide 1 enters on top of slide 2.
      final backward = await tester.startGesture(
        tester.getCenter(find.byType(OnboardingScreen)),
      );
      await backward.moveBy(const Offset(60, 0));
      await tester.pump();
      await backward.moveBy(const Offset(120, 0));
      await tester.pump();
      expect(find.byKey(revealKey), findsOneWidget);
      expect(find.text('Temukan pedagang di sekitarmu.'), findsOneWidget);
      expect(find.text('Pantau lokasinya langsung di peta.'), findsOneWidget);

      await backward.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(revealKey), findsNothing);
      expect(find.text('Temukan pedagang di sekitarmu.'), findsOneWidget);
      expect(find.text('Pantau lokasinya langsung di peta.'), findsNothing);
      expect(find.byType(OnboardingRadarMap), findsOneWidget);
    },
  );

  testWidgets('Onboarding cancels a partial swipe without changing slide', (
    tester,
  ) async {
    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(OnboardingScreen)),
    );
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('onboarding-curtain-reveal')),
      findsOneWidget,
    );
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey('onboarding-curtain-reveal')),
      findsNothing,
    );
    expect(find.text('Temukan pedagang di sekitarmu.'), findsOneWidget);
    expect(find.text('Pantau lokasinya langsung di peta.'), findsNothing);
  });

  testWidgets('Onboarding progress dots jump to Slide 3 and back to Slide 1', (
    tester,
  ) async {
    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('Lewati'), findsOneWidget);
    expect(find.text('3 / 3'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Halaman 3'));
    await tester.pumpAndSettle();

    expect(find.text('Minta pedagang tunggu di titik temu.'), findsOneWidget);
    expect(find.text('Lewati'), findsNothing);
    expect(find.text('3 / 3'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Halaman 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520));

    expect(find.text('Temukan pedagang di sekitarmu.'), findsOneWidget);
    expect(find.text('Lewati'), findsOneWidget);
    expect(find.text('3 / 3'), findsNothing);
  });

  testWidgets('Onboarding Slide 2 interactive vendor pins update telemetry', (
    tester,
  ) async {
    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    await tester.tap(find.bySemanticsLabel('Halaman 2'));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingLiveMapShowcase), findsOneWidget);
    expect(find.text('Lewati'), findsOneWidget);
    expect(find.text('Sayur Bu Siti'), findsOneWidget);
    expect(find.text('85 m'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Bakso Mas Eko, 160 m'));
    await tester.pumpAndSettle();

    expect(find.text('Bakso Mas Eko'), findsOneWidget);
    expect(find.text('160 m'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Roti Hangat, 240 m'));
    await tester.pumpAndSettle();

    expect(find.text('Roti Hangat'), findsOneWidget);
    expect(find.text('240 m'), findsOneWidget);
  });

  testWidgets('Onboarding fits cleanly on compact 360x640 viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Halaman 2'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Halaman 3'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Login validates empty inputs', (tester) async {
    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
      ),
    );

    await tester.tap(find.text('Masuk'));
    await tester.pump();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
  });

  testWidgets('Register validates mismatched password confirmation', (
    tester,
  ) async {
    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const RegisterScreen(),
        ),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Budi Santoso');
    await tester.enterText(fields.at(1), 'budi@example.com');
    await tester.enterText(fields.at(2), '081234567890');
    await tester.enterText(fields.at(3), 'Password123!');
    await tester.enterText(fields.at(4), 'Different123!');

    await tester.tap(find.text('Daftar'));
    await tester.pump();
    expect(find.text('Konfirmasi password tidak cocok'), findsOneWidget);
  });

  testWidgets('Customer and Vendor shells show all 5 PRD tabs', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final customerRouter = GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => CustomerShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/home', builder: (_, _) => const Text('H')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/map', builder: (_, _) => const Text('M')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/fav', builder: (_, _) => const Text('F')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/act', builder: (_, _) => const Text('A')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/prof', builder: (_, _) => const Text('P')),
              ],
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(
        theme: WorkspaceTheme.light(),
        routerConfig: customerRouter,
      ),
    );
    for (final label in ['Beranda', 'Peta', 'Favorit', 'Aktivitas', 'Profil']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);

    final vendorRouter = GoRouter(
      initialLocation: '/dash',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => VendorShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/dash', builder: (_, _) => const Text('D')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/loc', builder: (_, _) => const Text('L')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/req', builder: (_, _) => const Text('R')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/sch', builder: (_, _) => const Text('S')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/vprof', builder: (_, _) => const Text('VP')),
              ],
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(
        theme: WorkspaceTheme.light(),
        routerConfig: vendorRouter,
      ),
    );
    for (final label in [
      'Dashboard',
      'Lokasi',
      'Permintaan',
      'Jadwal',
      'Profil',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Navigating from Login to Register works and stays open', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'dekatin_onboarding_done': true});
    final prefs = await SharedPreferences.getInstance();
    final storage = TokenStorage(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: const DekatinApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke Dekat.in'), findsOneWidget);

    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Buat Akun Dekat.in'), findsOneWidget);
  });

  testWidgets(
    'Login screen shows modern hero, remembers email, navigates to forgot password, and fits 360x640',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'dekatin_remembered_email': 'pelanggan@dekatin.id',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = TokenStorage(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [tokenStorageProvider.overrideWithValue(storage)],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Selamat\nDatang'), findsOneWidget);
      expect(find.text('Masuk ke Dekat.in'), findsOneWidget);
      expect(find.text('Ingat saya'), findsOneWidget);
      expect(find.text('Lupa password?'), findsOneWidget);
      expect(find.text('pelanggan@dekatin.id'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Lupa password?'));
      await tester.pumpAndSettle();

      expect(find.text('Atur Ulang\nPassword'), findsOneWidget);
      expect(find.text('Kirim Kode OTP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Register screen shows modern hero and fits 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const RegisterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mulai\nSekarang!'), findsOneWidget);
    expect(find.text('Buat Akun Dekat.in'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Radar HUD primitives render cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WorkspaceTheme.light(),
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                SignalProgressBar(value: 0.65, trailingLabel: '120 m'),
                SizedBox(height: 12),
                Row(
                  children: [
                    CircularActionButton.dark(icon: Icons.chevron_right_rounded),
                    SizedBox(width: 8),
                    CircularActionButton.hud(icon: Icons.gps_fixed_rounded),
                  ],
                ),
                SizedBox(height: 12),
                LimeBeaconMarker(label: 'Bakso Mas Eko'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('120 m'), findsOneWidget);
    expect(find.text('Bakso Mas Eko'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'CustomerShell with CustomerHomeScreen fits compact 360x640 viewport',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = await _fakeStorage();
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => CustomerShell(navigationShell: shell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/home',
                    builder: (_, _) => const CustomerHomeScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/map', builder: (_, _) => const Text('M')),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/fav', builder: (_, _) => const Text('F')),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/act', builder: (_, _) => const Text('A')),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/prof', builder: (_, _) => const Text('P')),
                ],
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStorageProvider.overrideWithValue(storage),
            categoriesProvider.overrideWith((_) async => const <VendorCategory>[]),
            notificationsProvider.overrideWith(_EmptyNotificationsController.new),
            nearbyDiscoveryProvider.overrideWith(_FakeNearbyDiscoveryController.new),
          ],
          child: MaterialApp.router(
            theme: WorkspaceTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('RADAR PEDAGANG AKTIF'), findsOneWidget);
      expect(find.text('Buka Peta'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.text('Bakso Pak Budi'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Bakso Pak Budi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Optional AppUpdateDialog renders cleanly on 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var dismissed = false;
    String? launchedUrl;
    const info = AppUpdateInfo(
      latestVersion: '1.1.0',
      minSupportedVersion: '1.0.0',
      forceUpdate: false,
      androidUrl: 'https://dekat.in/download/android',
      iosUrl: '',
      releaseNotes: 'Tampilan baru lebih cepat dan stabil.',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: WorkspaceTheme.light(),
        home: Scaffold(
          body: AppUpdateDialog(
            currentVersion: '1.0.0',
            info: info,
            isForced: false,
            onDismiss: () => dismissed = true,
            onLaunchUrl: (url) async => launchedUrl = url,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('VERSI BARU TERSEDIA'), findsOneWidget);
    expect(find.text('v1.0.0'), findsOneWidget);
    expect(find.text('v1.1.0'), findsOneWidget);
    expect(find.text('Tampilan baru lebih cepat dan stabil.'), findsOneWidget);
    expect(find.text('Update Sekarang'), findsOneWidget);
    expect(find.text('Nanti Saja'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Update Sekarang'));
    await tester.pumpAndSettle();
    expect(launchedUrl, 'https://dekat.in/download/android');

    await tester.tap(find.text('Nanti Saja'));
    await tester.pumpAndSettle();
    expect(dismissed, isTrue);
  });

  testWidgets('Force AppUpdateDialog hides dismiss action on 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const info = AppUpdateInfo(
      latestVersion: '2.0.0',
      minSupportedVersion: '2.0.0',
      forceUpdate: true,
      androidUrl: 'https://dekat.in/download/android',
      iosUrl: '',
      releaseNotes: 'Pembaruan keamanan wajib untuk melanjutkan.',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: WorkspaceTheme.light(),
        home: const Scaffold(
          body: AppUpdateDialog(
            currentVersion: '1.0.0',
            info: info,
            isForced: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PEMBARUAN WAJIB'), findsOneWidget);
    expect(find.text('Update Sekarang'), findsOneWidget);
    expect(find.text('Nanti Saja'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'AppUpdateDialog resolves relative backend URL and shows size and SHA-256 on 360x640',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? launchedUrl;
      const info = AppUpdateInfo(
        latestVersion: '1.3.0',
        minSupportedVersion: '1.0.0',
        forceUpdate: false,
        androidUrl: '/api/v1/app/download/android',
        iosUrl: '',
        apkSha256: 'abcdef0123456789abcdef0123456789',
        apkSizeBytes: 19293798,
        releaseNotes: 'Unduhan aman langsung dari backend Dekat.in.',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: WorkspaceTheme.light(),
          home: Scaffold(
            body: AppUpdateDialog(
              currentVersion: '1.0.0',
              info: info,
              isForced: false,
              resolveUrl: (u) => u.startsWith('/') ? 'https://api.dekat.in$u' : u,
              onLaunchUrl: (url) async => launchedUrl = url,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('18.4 MB'), findsOneWidget);
      expect(find.text('SHA-256: abcdef012345…'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Update Sekarang'));
      await tester.pumpAndSettle();
      expect(launchedUrl, 'https://api.dekat.in/api/v1/app/download/android');
    },
  );

  testWidgets('ForgotPasswordScreen validates Step 1 on 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ForgotPasswordScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kirim Kode OTP'));
    await tester.pump();
    expect(find.text('Email atau nomor WhatsApp wajib diisi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ForgotPasswordScreen validates Step 2 on 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = await _fakeStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          forgotPasswordProvider.overrideWith(
            _StepTwoForgotPasswordController.new,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ForgotPasswordScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verifikasi Kode OTP'), findsOneWidget);
    expect(find.text('Berlaku 00:59'), findsOneWidget);
    expect(find.text('Kirim ulang (59d)'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '123456');
    await tester.enterText(fields.at(1), 'PasswordBaru1!');
    await tester.enterText(fields.at(2), 'TidakSama1!');
    await tester.ensureVisible(find.text('Simpan Password Baru'));
    await tester.tap(find.text('Simpan Password Baru'));
    await tester.pump();

    expect(find.text('Konfirmasi password tidak cocok'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _StepTwoForgotPasswordController extends ForgotPasswordController {
  @override
  ForgotPasswordState build() => const ForgotPasswordState(
    step: ForgotPasswordStep.verifyAndReset,
    identifier: '081234567890',
    otpTtlSeconds: 60,
    remainingSeconds: 59,
    cooldownSeconds: 59,
    infoMessage:
        'Jika akun terdaftar dengan nomor WhatsApp aktif, kode OTP telah dikirim.',
  );
}

class _EmptyNotificationsController extends NotificationsController {
  @override
  AsyncValue<List<AppNotification>> build() =>
      const AsyncData(<AppNotification>[]);

  @override
  Future<void> load() async {}
}

class _FakeNearbyDiscoveryController extends NearbyDiscoveryController {
  @override
  NearbyDiscoveryState build() => NearbyDiscoveryState(
    latitude: -6.2,
    longitude: 106.8,
    radiusMeters: 500,
    vendors: [
      NearbyVendor(
        vendorId: 'v-1',
        businessName: 'Bakso Pak Budi',
        categoryId: 'c-1',
        categoryName: 'Makanan',
        categorySlug: 'makanan',
        latitude: -6.2005,
        longitude: 106.8005,
        distanceMeters: 120,
        locationStatus: 'FRESH',
        locationUpdatedAt: DateTime.now(),
      ),
    ],
  );

  @override
  Future<void> locateAndLoad() async {}

  @override
  Future<void> loadNearby() async {}
}
