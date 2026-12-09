import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';
import 'user_service.dart';

class AuthService {
  final FirebaseAuth _auth;
  final UserService _userService;

  AuthService({FirebaseAuth? auth, UserService? userService})
    : _auth = auth ?? FirebaseAuth.instance,
      _userService = userService ?? UserService();

  Future<UserModel> signUp({
    required String name,
    required String email,
    required String password,
    String phone = '',
    String userType = 'customer',
    String? profileImageUrl,
  }) async {
    final String normalizedUserType = userType.trim().toLowerCase();

    if (normalizedUserType != 'customer' && normalizedUserType != 'vendor') {
      throw ArgumentError('userType must be customer or vendor.');
    }

    try {
      final UserCredential credential = await _auth
          .createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          );

      final User? firebaseUser = credential.user;

      if (firebaseUser == null) {
        throw Exception(
          'Firebase account was created but user data is unavailable.',
        );
      }

      final DateTime now = DateTime.now().toUtc();

      final UserModel user = UserModel(
        id: firebaseUser.uid,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        userType: normalizedUserType,
        profileImageUrl: profileImageUrl,
        createdAt: now,
        updatedAt: now,
      );

      try {
        await _userService.createUser(user);
      } catch (e) {
        await _auth.signOut();

        throw Exception(
          'Account was created in Firebase Authentication, '
          'but the user profile could not be saved in Firestore. '
          'Details: $e',
        );
      }

      return user;
    } on FirebaseAuthException catch (e) {
      throw Exception(_getAuthErrorMessage(e));
    } catch (e) {
      throw Exception('Sign up failed: $e');
    }
  }

  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final User? firebaseUser = credential.user;

      if (firebaseUser == null) {
        throw Exception('Signed-in user is unavailable.');
      }

      final UserModel? user = await _userService.getUserById(firebaseUser.uid);

      if (user == null) {
        throw Exception('User profile was not found in Firestore.');
      }

      return user;
    } on FirebaseAuthException catch (e) {
      throw Exception(_getAuthErrorMessage(e));
    } catch (e) {
      throw Exception('Sign in failed: $e');
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw Exception('Sign out failed: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Sign out failed: $e');
    }
  }

  User? getCurrentUser() {
    return _auth.currentUser;
  }

  Stream<User?> authStateChanges() {
    return _auth.authStateChanges();
  }

  Future<void> resetPassword({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw Exception(_getAuthErrorMessage(e));
    } catch (e) {
      throw Exception('Password reset failed: $e');
    }
  }

  String _getAuthErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'The email address is invalid.';

      case 'email-already-in-use':
        return 'This email address is already in use.';

      case 'weak-password':
        return 'The password is too weak.';

      case 'user-disabled':
        return 'This user account has been disabled.';

      case 'user-not-found':
        return 'No account was found for this email.';

      case 'wrong-password':
        return 'The password is incorrect.';

      case 'invalid-credential':
        return 'The email or password is incorrect.';

      case 'too-many-requests':
        return 'Too many requests. Please try again later.';

      case 'network-request-failed':
        return 'A network error occurred. Please check your connection.';

      case 'operation-not-allowed':
        return 'Email and password authentication is not enabled.';

      default:
        return error.message ?? 'An authentication error occurred.';
    }
  }
}
