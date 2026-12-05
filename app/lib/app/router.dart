import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_providers.dart';
import '../features/auth/application/registration_controller.dart';
import '../features/auth/domain/app_user.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/auth/presentation/sign_up_screen.dart';
import '../features/catalog/presentation/artwork_detail_screen.dart';
import '../features/debug/presentation/r2_image_debug_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/interactions/presentation/saved_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/preferences/presentation/preferences_screen.dart';
import '../features/profile/application/user_profile_providers.dart';
import '../features/profile/domain/user_profile.dart';
import '../features/profile/presentation/profile_error_screen.dart';
import '../features/profile/presentation/profile_design_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/recommendations/presentation/demo_sponsored_detail_screen.dart';
import '../features/splash/presentation/splash_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final registration = ref.read(registrationControllerProvider);
      final profile = ref.read(userProfileProvider);
      final location = state.matchedLocation;
      final isAuthRoute = location == '/sign-in' || location == '/sign-up';

      if (kDebugMode && location == '/debug/r2-image') {
        return null;
      }

      if (registration.isLoading && location == '/sign-up') {
        return null;
      }

      if (registration.hasError && location == '/sign-up') {
        return null;
      }

      if (auth.hasError && !auth.hasValue) {
        return isAuthRoute ? null : '/sign-in';
      }

      if (auth.isLoading && !auth.hasValue) {
        return location == '/splash' ? null : '/splash';
      }

      final user = auth.value;
      if (user == null) {
        return isAuthRoute ? null : '/sign-in';
      }

      if (profile.hasError) {
        return location == '/profile-error' ? null : '/profile-error';
      }

      if (profile.isLoading) {
        return location == '/splash' ? null : '/splash';
      }

      final profileValue = profile.value;
      if (profileValue != null && profileValue.uid != user.uid) {
        return location == '/splash' ? null : '/splash';
      }

      final onboardingComplete = profileValue?.onboardingCompleted ?? false;
      if (!onboardingComplete) {
        return location == '/onboarding' ? null : '/onboarding';
      }

      if (location == '/splash' ||
          isAuthRoute ||
          location == '/onboarding' ||
          location == '/profile-error') {
        return '/';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/sign-in',
        name: 'sign-in',
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: '/sign-up',
        name: 'sign-up',
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/profile-error',
        name: 'profile-error',
        builder: (context, state) => const ProfileErrorScreen(),
      ),
      GoRoute(
        path: '/',
        name: 'home',
        builder: (context, state) => const HomeScreen(),
      ),
      if (kDebugMode)
        GoRoute(
          path: '/debug/r2-image',
          name: 'debug-r2-image',
          builder: (context, state) => const R2ImageDebugScreen(),
        ),
      GoRoute(
        path: '/saved',
        name: 'saved',
        builder: (context, state) => const SavedScreen(),
      ),
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/profile/design',
        name: 'profile-design',
        builder: (context, state) => const ProfileDesignScreen(),
      ),
      GoRoute(
        path: '/preferences',
        name: 'preferences',
        builder: (context, state) => const PreferencesScreen(),
      ),
      GoRoute(
        path: '/sponsored/the-wound',
        name: 'sponsored-the-wound',
        builder: (context, state) => const DemoSponsoredDetailScreen(),
      ),
      GoRoute(
        path: '/artworks/:artworkId',
        name: 'artwork-detail',
        builder: (context, state) => ArtworkDetailScreen(
          artworkId: state.pathParameters['artworkId']!,
        ),
      ),
    ],
  );

  ref.onDispose(() {
    refresh.dispose();
    router.dispose();
  });

  return router;
});

class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    _authSubscription = ref.listen<AsyncValue<AppUser?>>(
      authStateProvider,
      (previous, next) => notifyListeners(),
    );
    _registrationSubscription = ref.listen<AsyncValue<void>>(
      registrationControllerProvider,
      (previous, next) => notifyListeners(),
    );
    _profileSubscription = ref.listen<AsyncValue<UserProfile?>>(
      userProfileProvider,
      (previous, next) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AsyncValue<AppUser?>> _authSubscription;
  late final ProviderSubscription<AsyncValue<void>> _registrationSubscription;
  late final ProviderSubscription<AsyncValue<UserProfile?>>
  _profileSubscription;
  bool _disposed = false;

  @override
  void dispose() {
    if (!_disposed) {
      _authSubscription.close();
      _registrationSubscription.close();
      _profileSubscription.close();
      _disposed = true;
    }
    super.dispose();
  }
}
