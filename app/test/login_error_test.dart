import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nuestro_rincon/backend.dart';

void main() {
  test('Google cancellation is different from authentication failure', () {
    expect(
      Backend.loginErrorMessage(
        const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
      ),
      'Inicio de sesión cancelado.',
    );
  });
  test('Firebase authentication shows a player-facing message', () {
    expect(
      Backend.loginErrorMessage(
        FirebaseAuthException(code: 'invalid-credential'),
      ),
      'No pudimos completar el acceso.',
    );
  });
  test('Offline and unknown errors never disclose provider details', () {
    expect(
      Backend.loginErrorMessage(
        FirebaseAuthException(code: 'network-request-failed'),
      ),
      'No hay conexión ahora mismo',
    );
    expect(
      Backend.loginErrorMessage(StateError('internal transport detail')),
      'No pudimos completar el acceso.',
    );
  });
  test(
    'Database permission failure is not reported as Google login disabled',
    () {
      final message = Backend.loginErrorMessage(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      expect(message, 'Tu cuenta no tiene permiso para esta acción.');
      expect(message, isNot(contains('Google esté habilitado')));
    },
  );
}
