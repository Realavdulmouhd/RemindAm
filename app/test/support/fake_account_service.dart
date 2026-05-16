import 'dart:async';

import 'package:remindam/src/cloud/account.dart';

/// Stands in for Google sign-in. Signing in always succeeds as [userId]
/// unless [failSignIn] is set.
class FakeAccountService implements AccountService {
  FakeAccountService(this.current);
  @override
  AccountState current;
  final _changes = StreamController<AccountState>.broadcast();
  int signIns = 0;
  int signOuts = 0;

  @override
  Stream<AccountState> get changes => _changes.stream;

  String userId = 'owner-a';
  Object? failSignIn;

  /// Runs after a successful sign-in, for example to tell a fake server who
  /// is now signed in.
  void Function()? onSignIn;

  @override
  Future<void> signInWithGoogle() async {
    signIns++;
    if (failSignIn != null) throw failSignIn!;
    current = SignedIn(userId: userId, email: 'owner@example.test');
    onSignIn?.call();
    _changes.add(current);
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    current = const SignedOut();
    _changes.add(current);
  }
}
