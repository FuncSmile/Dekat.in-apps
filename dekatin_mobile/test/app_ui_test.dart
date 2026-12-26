import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dekatin_mobile/app.dart';
import 'package:dekatin_mobile/core/network/token_storage.dart';
import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/features/auth/login_screen.dart';
import 'package:dekatin_mobile/features/auth/onboarding_radar_map.dart';
import 'package:dekatin_mobile/features/auth/onboarding_screen.dart';
import 'package:dekatin_mobile/features/auth/register_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_shell.dart';
import 'package:dekatin_mobile/features/vendor/vendor_shell.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';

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
}
