import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/customer/home_screen.dart';
import 'screens/customer/checkout_screen.dart';
import 'screens/rider/rider_dashboard.dart';
import 'screens/auth/onboarding_screen.dart';
import 'screens/customer/profile_screen.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  
  final authProvider = AuthProvider();
  await authProvider.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => CartProvider()),
      ],
      child: const PrettyFreshApp(),
    ),
  );
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class PrettyFreshApp extends StatelessWidget {
  const PrettyFreshApp({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final _router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/',
      refreshListenable: authProvider,
      redirect: (context, state) {
        final isLoggedIn = authProvider.isAuthenticated;
        final user = authProvider.user;

        final bool isProfileIncomplete = isLoggedIn &&
            (user == null ||
                user['phone'] == null ||
                user['phone'].toString().trim().isEmpty ||
                user['address'] == null ||
                user['address'].toString().trim().isEmpty ||
                user['address'].toString().trim() == 'Not Provided');

        final isGoingToOnboarding = state.matchedLocation == '/onboarding';
        final isGoingToLogin = state.matchedLocation == '/login';
        final isGoingToRegister = state.matchedLocation == '/register';
        final isGoingToCheckout = state.matchedLocation == '/checkout';

        // 1. If profile is incomplete, force onboarding
        if (isProfileIncomplete) {
          if (!isGoingToOnboarding) {
            final from = state.uri.queryParameters['from'] ?? state.uri.toString();
            return '/onboarding?from=${Uri.encodeComponent(from)}';
          }
          return null;
        }

        // 2. If onboarding is complete but trying to go to onboarding, redirect to 'from' or '/'
        if (isGoingToOnboarding && !isProfileIncomplete) {
          final from = state.uri.queryParameters['from'] ?? '/';
          return from;
        }

        // 3. If guest tries to access checkout, redirect to login
        if (isGoingToCheckout && !isLoggedIn) {
          return '/login?from=%2Fcheckout';
        }

        // 4. If guest tries to access onboarding directly, redirect to login
        if (isGoingToOnboarding && !isLoggedIn) {
          return '/login?from=%2Fonboarding';
        }

        // 5. If logged in and trying to access login/register, send them back to 'from' or '/'
        if (isLoggedIn && (isGoingToLogin || isGoingToRegister)) {
          final from = state.uri.queryParameters['from'] ?? '/';
          return from;
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (context, state) {
            final from = state.uri.queryParameters['from'];
            return OnboardingScreen(from: from);
          },
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) {
            final from = state.uri.queryParameters['from'];
            return LoginScreen(from: from);
          },
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) {
            final from = state.uri.queryParameters['from'];
            return RegisterScreen(from: from);
          },
        ),
        GoRoute(
          path: '/',
          builder: (context, state) {
            if (authProvider.userRole == 'rider') {
              return const RiderDashboard();
            }
            final tabParam = state.uri.queryParameters['tab'];
            int initialTab = 0;
            if (tabParam == 'cart') initialTab = 1;
            if (tabParam == 'wallet') initialTab = 2;
            if (tabParam == 'bazaar') initialTab = 3;
            if (tabParam == 'orders') initialTab = 4;
            return HomeScreen(initialTab: initialTab);
          },
        ),
        GoRoute(
          path: '/checkout',
          builder: (context, state) => const CheckoutScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
      ],
    );

    return MaterialApp.router(
      title: 'PrettyFresh',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          primary: const Color(0xFF2E7D32),
          secondary: const Color(0xFF8BC34A),
          background: const Color(0xFFF8FAF7),
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAF7),
        useMaterial3: true,
      ),
      routerConfig: _router,
    );
  }
}
