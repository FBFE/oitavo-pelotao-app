import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'models/team_member.dart';
import 'models/user_profile.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/registration_screen.dart';
import 'screens/team_selection_screen.dart';
import 'services/profile_repository.dart';
import 'services/team_repository.dart';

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
          brightness: Brightness.light,
          surface: const Color(0xFFFFFEFB),
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F3EE),
        cardTheme: CardThemeData(
          elevation: 0,
          color: const Color(0xFFFFFEFB),
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE6E5DE)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F3EE),
          foregroundColor: forest,
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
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
        return ProfileGate(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class ProfileGate extends StatefulWidget {
  const ProfileGate({required this.user, super.key});

  final User user;

  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _profileStream;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _memberStream;

  @override
  void initState() {
    super.initState();
    _profileStream = ProfileRepository().watchProfile(widget.user.uid);
    _memberStream = TeamRepository().watchMember(widget.user.uid);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profileStream,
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
          return RegistrationScreen(user: widget.user);
        }

        try {
          final profile = UserProfile.fromMap(
            widget.user.uid,
            document.data()!,
          );
          return _memberGate(profile);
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

  Widget _memberGate(UserProfile profile) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _memberStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ProblemScreen(
            message:
                'Não foi possível carregar os dados da equipe: ${snapshot.error}',
            onSignOut: FirebaseAuth.instance.signOut,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }

        final document = snapshot.data;
        if (document == null || !document.exists || document.data() == null) {
          return TeamSelectionScreen(profile: profile);
        }

        try {
          final member = TeamMember.fromDocument(document);
          if (!serviceTeamNames.contains(member.teamId)) {
            return TeamSelectionScreen(profile: profile);
          }
          return HomeScreen(
            profile: profile,
            teamId: member.teamId,
            onSignOut: FirebaseAuth.instance.signOut,
          );
        } on FormatException catch (error) {
          return _ProblemScreen(
            message: 'Os dados da equipe estão incompletos: ${error.message}',
            onSignOut: FirebaseAuth.instance.signOut,
          );
        } on TypeError {
          return _ProblemScreen(
            message: 'Os dados da equipe estão em formato inválido.',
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
