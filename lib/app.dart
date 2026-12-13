import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'models/user_profile.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/registration_screen.dart';
import 'services/profile_repository.dart';

class PelotaoApp extends StatelessWidget {
  const PelotaoApp({super.key});

  @override
  Widget build(BuildContext context) {
    const forest = Color(0xFF1F3A32);
    const gold = Color(0xFFC19A57);

    return MaterialApp(
      title: 'Oitavo Pelotão',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: forest,
          primary: forest,
          secondary: gold,
          surface: const Color(0xFFFFFEFB),
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F3EE),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F3EE),
          foregroundColor: forest,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD8DDD7)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD8DDD7)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: forest, width: 1.5),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  Future<void> _signInWithGoogle() async {
    if (!kIsWeb) {
      throw UnsupportedError('O login Google está configurado para Web.');
    }

    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    await FirebaseAuth.instance.signInWithPopup(provider);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ProblemScreen(
            message: 'Não foi possível verificar seu login. ${snapshot.error}',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }

        final user = snapshot.data;
        if (user == null) {
          return LoginScreen(onGoogleSignIn: _signInWithGoogle);
        }
        return ProfileGate(user: user);
      },
    );
  }
}

class ProfileGate extends StatelessWidget {
  const ProfileGate({required this.user, super.key});

  final User user;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ProfileRepository().watchProfile(user.uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ProblemScreen(
            message: 'Não foi possível carregar seu perfil. ${snapshot.error}',
            onSignOut: FirebaseAuth.instance.signOut,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }

        final document = snapshot.data;
        if (document == null || !document.exists || document.data() == null) {
          return RegistrationScreen(user: user);
        }

        try {
          final profile = UserProfile.fromMap(user.uid, document.data()!);
          return ProfileScreen(
            profile: profile,
            onSignOut: FirebaseAuth.instance.signOut,
          );
        } on FormatException catch (error) {
          return _ProblemScreen(
            message: 'Os dados do perfil estão incompletos: ${error.message}',
            onSignOut: FirebaseAuth.instance.signOut,
          );
        } on TypeError {
          return _ProblemScreen(
            message: 'Os dados salvos do perfil estão em formato inválido.',
            onSignOut: FirebaseAuth.instance.signOut,
          );
        }
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _ProblemScreen extends StatelessWidget {
  const _ProblemScreen({required this.message, this.onSignOut});

  final String message;
  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                if (onSignOut != null) ...[
                  const SizedBox(height: 20),
                  OutlinedButton(
                    onPressed: onSignOut,
                    child: const Text('Sair da conta'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
