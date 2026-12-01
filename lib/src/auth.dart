import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase_options.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.demo = false,
  });
  final String id;
  final String name;
  final String email;
  final bool demo;

  String get firstName {
    final source = name.trim().isNotEmpty
        ? name.trim()
        : email.split('@').first;
    final first = source.split(RegExp(r'\s+')).first;
    return first.isEmpty
        ? 'there'
        : first[0].toUpperCase() + first.substring(1);
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class AuthService {
  /// True when Firebase is configured and real accounts work.
  bool get cloudReady;
  AppUser? get current;
  Stream<AppUser?> get changes;
  Future<void> signIn(String email, String password);
  Future<void> register(String name, String email, String password);
  Future<void> signInWithGoogle();
  Future<void> resetPassword(String email);
  Future<void> signOut();
  Future<void> deleteAccount();

  /// Offline sample-data mode, only offered when Firebase is not configured.
  Future<void> startDemo();

  static Future<AuthService> create() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      return FirebaseAuthService(FirebaseAuth.instance);
    } catch (error) {
      debugPrint('BaiBills: Firebase unavailable, using demo mode ($error)');
      return DemoAuthService();
    }
  }
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth);
  final FirebaseAuth _auth;
  bool _googleInitialized = false;

  @override
  bool get cloudReady => true;

  AppUser? _map(User? user) => user == null
      ? null
      : AppUser(
          id: user.uid,
          name: user.displayName ?? '',
          email: user.email ?? '',
        );

  @override
  AppUser? get current => _map(_auth.currentUser);

  @override
  Stream<AppUser?> get changes => _auth.userChanges().map(_map);

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_message(error.code));
    } on GoogleSignInException catch (error) {
      throw AuthFailure(switch (error.code) {
        GoogleSignInExceptionCode.canceled =>
          'Google sign-in was cancelled. If you picked an account, check the '
              'SHA-1/SHA-256 fingerprints in Firebase.',
        GoogleSignInExceptionCode.clientConfigurationError =>
          'Google sign-in is not configured for this app yet (Firebase / '
              'google-services.json).',
        _ => 'Google sign-in failed. Please try again.',
      });
    }
  }

  @override
  Future<void> signIn(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<void> register(String name, String email, String password) =>
      _guard(() async {
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final user = credential.user!;
        await user.updateDisplayName(name.trim());
        await user.reload();
        unawaited(user.sendEmailVerification().catchError((_) {}));
      });

  @override
  Future<void> signInWithGoogle() => _guard(() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider()..addScope('email'));
      return;
    }
    // Android: native Credential Manager account picker. Passing the Firebase
    // Web OAuth client ID ensures Credential Manager works even if R8 shrinks
    // the generated `default_web_client_id` string resource.
    final google = GoogleSignIn.instance;
    if (!_googleInitialized) {
      await google.initialize(
        serverClientId:
            '646014011753-ce1qrvfd3dgreskeb29pdji5bqn1uulj.apps.googleusercontent.com',
      );
      _googleInitialized = true;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthFailure('Google did not return a sign-in token.');
    }
    await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
  });

  @override
  Future<void> resetPassword(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> signOut() async {
    if (!kIsWeb && _googleInitialized) {
      // Show the account picker again next time.
      await GoogleSignIn.instance.signOut().catchError((_) {});
    }
    await _auth.signOut();
  }

  @override
  Future<void> deleteAccount() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.delete();
    if (!kIsWeb && _googleInitialized) {
      await GoogleSignIn.instance.signOut().catchError((_) {});
    }
  });

  @override
  Future<void> startDemo() async => throw const AuthFailure(
    'Demo mode is turned off when real accounts are configured.',
  );

  static String _message(String code) => switch (code) {
    'invalid-email' => 'That email address doesn’t look right.',
    'user-disabled' => 'This account has been disabled.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Incorrect email or password.',
    'email-already-in-use' =>
      'An account already uses this email. Sign in instead.',
    'weak-password' => 'Choose a stronger password (at least 8 characters).',
    'network-request-failed' =>
      'No internet connection. Try again when online.',
    'too-many-requests' => 'Too many attempts. Wait a moment and try again.',
    'popup-closed-by-user' ||
    'web-context-canceled' ||
    'canceled' ||
    'cancelled' => 'Google sign-in was cancelled.',
    'operation-not-allowed' =>
      'This sign-in method is not enabled in Firebase Authentication.',
    'requires-recent-login' =>
      'For security, sign out and sign in again before deleting your account.',
    _ => 'Sign-in failed ($code). Please try again.',
  };
}

/// Used when Firebase is not configured: accounts are disabled and a clearly
/// labelled sample-data mode stores bills on this device only.
class DemoAuthService implements AuthService {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _current;

  static const demoUser = AppUser(
    id: 'demo',
    name: 'Guest',
    email: 'Demo · this device only',
    demo: true,
  );

  @override
  bool get cloudReady => false;

  @override
  AppUser? get current => _current;

  @override
  Stream<AppUser?> get changes => _controller.stream;

  static const _notReady = AuthFailure(
    'Accounts aren’t connected in this build yet. Try the demo below.',
  );

  @override
  Future<void> signIn(String email, String password) async => throw _notReady;
  @override
  Future<void> register(String name, String email, String password) async =>
      throw _notReady;
  @override
  Future<void> signInWithGoogle() async => throw _notReady;
  @override
  Future<void> resetPassword(String email) async => throw _notReady;

  @override
  Future<void> startDemo() async {
    _current = demoUser;
    _controller.add(_current);
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }

  @override
  Future<void> deleteAccount() => signOut();
}
