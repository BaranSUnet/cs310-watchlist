import 'dart:math';

import 'package:cs310_watchlist/main.dart' as app;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android app signs up, signs out, and signs in with Firebase', (
    tester,
  ) async {
    await app.main();
    final auth = FirebaseAuth.instance;
    await auth.signOut();
    await tester.pumpAndSettle();
    final email =
        'step3-test-${DateTime.now().microsecondsSinceEpoch}@example.com';
    final password = List.generate(
      22,
      (_) => Random.secure().nextInt(36).toRadixString(36),
    ).join();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> fill(String value) async {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), email);
      await tester.enterText(fields.at(1), value);
    }

    String? uid;
    try {
      await tap(find.text('New here? Sign up'));
      await fill(password);
      await tap(find.text('Create account'));
      uid = auth.currentUser?.uid;
      expect(uid, isNotNull);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tap(find.byTooltip('Log out'));
      expect(auth.currentUser, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      await fill('wrong-password-on-purpose');
      await tap(find.text('Log in'));
      expect(find.text('Check your email and password.'), findsOneWidget);
      await fill(password);
      await tap(find.text('Log in'));
      expect(auth.currentUser?.uid, uid);
      expect(find.byType(NavigationBar), findsOneWidget);
    } finally {
      final user = auth.currentUser;
      if (uid != null && user?.uid == uid) await user?.delete();
      await auth.signOut();
      await tester.pumpAndSettle();
    }
  }, skip: !const bool.fromEnvironment('STEP3_LIVE_AUTH_TEST'));
}
