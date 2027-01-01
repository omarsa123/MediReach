import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/presentation/views/patient_home_view.dart';
import '../feature/auth/presentation/view/new_password_view.dart';
import '../feature/patient/view_model/patient_cubit.dart';
import '../core/services/deep_link_service.dart';
import '../core/services/user_preferences.dart';
import '../feature/auth/data/auth_repository.dart';
import '../feature/auth/presentation/cubit/auth_cubit.dart';
import '../feature/auth/presentation/cubit/auth_state.dart';
import '../feature/auth/presentation/view/auth_login_page.dart';
import '../feature/auth/presentation/view/doctor_login_view.dart';
import '../feature/auth/presentation/view/doctor_registration_view.dart';
import '../feature/auth/presentation/view/email_verification_view.dart';
import '../feature/auth/presentation/view/forgot_password_view.dart';
import '../feature/auth/presentation/view/onbarding_view.dart';
import '../feature/auth/presentation/view/patient_login_view.dart';
import '../feature/auth/presentation/view/patient_registration_view.dart';
import '../feature/auth/presentation/view/reset_password_view.dart';
import '../feature/auth/presentation/view/select_role.dart';
import '../feature/auth/presentation/view/splash_view.dart';
import '../feature/auth/widgets/auth_snack_bar.dart';
import '../feature/doctor/presentation/cubit/doctor_cubit.dart';
import '../feature/doctor/presentation/view/doctor_main_view.dart';

class Medireach extends StatefulWidget {
  const Medireach({super.key});

  @override
  State<Medireach> createState() => _MedireachState();
}

class _MedireachState extends State<Medireach> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();

    DeepLinkService.instance.onLink = _handleDeepLink;
    unawaited(DeepLinkService.instance.init());
  }

  @override
  void dispose() {
    DeepLinkService.instance.onLink = null;
    DeepLinkService.instance.dispose();
    super.dispose();
  }

  void _handleDeepLink(Uri uri) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (DeepLinkService.isGoogleCallback(uri)) {
        unawaited(_completeGoogleSignIn(uri));
        return;
      }

      final parsed = DeepLinkService.parse(uri);
      if (parsed == null) return;

      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        parsed.routeName,
        (route) => route.isFirst,
        arguments: parsed.arguments.isEmpty ? null : parsed.arguments,
      );
    });
  }

  Future<void> _completeGoogleSignIn(Uri uri) async {
    final navigator = _navigatorKey.currentState;
    final navContext = _navigatorKey.currentContext;
    if (navigator == null || navContext == null) return;

    final pending = await UserPreferences.getPendingGoogleLogin();
    final expectedRole = (pending['role'] ?? 'patient').toString();
    final rememberMe = pending['rememberMe'] == true;
    final parameters = DeepLinkService.extractOAuthParameters(uri);

    final oauthError = parameters['error_description'] ?? parameters['error'];
    final accessToken = parameters['access_token'] ?? '';
    final refreshToken = parameters['refresh_token'] ?? '';
    final code = parameters['code'] ?? '';

    if (oauthError != null && oauthError.isNotEmpty) {
      await UserPreferences.clearPendingGoogleLogin();
      _returnToLoginWithMessage(
        Uri.decodeComponent(oauthError.replaceAll('+', ' ')),
      );
      return;
    }

    if (accessToken.isEmpty && code.isEmpty) {
      await UserPreferences.clearPendingGoogleLogin();
      _returnToLoginWithMessage(
        'Google did not return a valid authentication session or code. Please try again.',
      );
      return;
    }

    final authCubit = navContext.read<AuthCubit>();
    final result = await authCubit.completeGoogleLogin(
      accessToken: accessToken,
      refreshToken: refreshToken,
      code: code,
      expectedRole: expectedRole,
      rememberMe: rememberMe,
    );

    await UserPreferences.clearPendingGoogleLogin();

    if (!mounted) return;

    if (result?.requiresRegistration == true) {
      navigator.pushNamedAndRemoveUntil(
        '/select_role',
        (route) => false,
        arguments: {
          'registrationToken': result!.registrationToken,
          'email': result.googleEmail,
          'name': result.googleName,
          'isGoogleRegistration': true,
        },
      );
      return;
    }

    final user = result?.user;
    if (user != null) {
      final destination = user.isDoctor ? '/doctor_dashboard' : '/patient_home';
      navigator.pushNamedAndRemoveUntil(destination, (route) => false);
      return;
    }

    final currentState = authCubit.state;
    final message = currentState is AuthError
        ? currentState.message
        : 'Google sign-in failed. Please try again.';
    _returnToLoginWithMessage(message);
  }

  void _returnToLoginWithMessage(String message) {
    _navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/auth_login',
      (route) => false,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigatorKey.currentContext;
      if (context == null) return;
      AuthSnackBar.show(context, message, type: AuthSnackBarType.error);
    });
  }

  static Map<String, String> _parseQuery(String? name) {
    if (name == null || !name.contains('?')) return {};
    final uri = Uri.tryParse(name.startsWith('/') ? 'app://$name' : name);
    return uri?.queryParameters ?? {};
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>(create: (_) => AuthCubit(AuthRepository())),
        BlocProvider<PatientCubit>(create: (_) => PatientCubit()),
        BlocProvider<DoctorCubit>(create: (_) => DoctorCubit()),
      ],
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: 'Inter',
          scaffoldBackgroundColor: Colors.white,
        ),
        home: const SplashView(),
        onGenerateRoute: (settings) {
          final name = settings.name ?? '';
          final query = _parseQuery(name);
          final path = name.split('?').first;

          if (path == '/email_verification') {
            final email =
                query['email'] ??
                (settings.arguments is Map
                    ? (settings.arguments as Map)['email']?.toString()
                    : settings.arguments is String
                    ? settings.arguments as String
                    : null);
            return MaterialPageRoute(
              settings: RouteSettings(name: path, arguments: {'email': email}),
              builder: (_) => EmailVerificationView(email: email),
            );
          }

          if (path == '/reset_password') {
            final dynamic args = settings.arguments;
            final String? email =
                query['email'] ??
                (args is String
                    ? args
                    : args is Map
                    ? args['email']?.toString()
                    : null);
            return MaterialPageRoute(
              settings: RouteSettings(name: path, arguments: {'email': email}),
              builder: (_) => ResetPasswordView(email: email),
            );
          }

          final routes = <String, WidgetBuilder>{
            '/onboarding': (_) => const OnbardingView(),
            '/select_role': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final data = args is Map
                  ? Map<String, dynamic>.from(args)
                  : <String, dynamic>{};
              return SelectRole(
                registrationToken: data['registrationToken']?.toString(),
                googleEmail: data['email']?.toString(),
                googleName: data['name']?.toString(),
              );
            },
            '/patient_register': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final data = args is Map
                  ? Map<String, dynamic>.from(args)
                  : <String, dynamic>{};
              return PatientRegistrationView(
                registrationToken: data['registrationToken']?.toString(),
                googleEmail: data['email']?.toString(),
                googleName: data['name']?.toString(),
              );
            },
            '/doctor_register': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final data = args is Map
                  ? Map<String, dynamic>.from(args)
                  : <String, dynamic>{};
              return DoctorRegistrationView(
                registrationToken: data['registrationToken']?.toString(),
                googleEmail: data['email']?.toString(),
                googleName: data['name']?.toString(),
              );
            },
            '/provider_register': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final data = args is Map
                  ? Map<String, dynamic>.from(args)
                  : <String, dynamic>{};
              return DoctorRegistrationView(
                registrationToken: data['registrationToken']?.toString(),
                googleEmail: data['email']?.toString(),
                googleName: data['name']?.toString(),
              );
            },
            '/patient_login': (_) => const PatientLoginView(),
            '/doctor_login': (_) => const DoctorLoginView(),
            '/provider_login': (_) => const DoctorLoginView(),
            '/forgot_password': (_) => const ForgotPasswordView(),
            '/reset_password': (_) => const ResetPasswordView(),
            '/email_verification': (_) => const EmailVerificationView(),
            '/doctor_dashboard': (_) => const DoctorMainView(),
            '/doctor_main': (_) => const DoctorMainView(),
            '/auth_login': (_) => const AuthLoginPage(),
            '/patient_home': (_) => const PatientHomeView(),
            '/new_password': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              if (args is! Map ||
                  args['email'] == null ||
                  args['otp'] == null) {
                return const Scaffold(
                  body: Center(child: Text('Invalid password reset session')),
                );
              }
              return NewPasswordView(
                email: args['email'].toString(),
                otp: args['otp'].toString(),
              );
            },
          };

          final builder = routes[path];
          if (builder != null) {
            return MaterialPageRoute(settings: settings, builder: builder);
          }
          return null;
        },
        onUnknownRoute: (settings) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(
              backgroundColor: Colors.white,
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        },
      ),
    );
  }
}
