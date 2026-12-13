import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oitavo_pelotao_app/app.dart';
import 'package:oitavo_pelotao_app/models/team_member.dart';
import 'package:oitavo_pelotao_app/models/user_profile.dart';
import 'package:oitavo_pelotao_app/screens/login_screen.dart';

void main() {
  test('app root is constructible', () {
    expect(const PelotaoApp(), isA<PelotaoApp>());
  });

  testWidgets('login screen offers Google only', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(onGoogleSignIn: () async {})),
    );

    expect(find.text('Continuar com Google'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('login screen fits a mobile viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(onGoogleSignIn: () async {})),
    );

    expect(tester.takeException(), isNull);
  });

  group('CPF validation', () {
    test('accepts a valid CPF with or without punctuation', () {
      expect(isValidCpf('529.982.247-25'), isTrue);
      expect(isValidCpf('52998224725'), isTrue);
    });

    test('rejects repeated digits and invalid check digits', () {
      expect(isValidCpf('111.111.111-11'), isFalse);
      expect(isValidCpf('529.982.247-24'), isFalse);
    });
  });

  test('formats CPF and Brazilian phone numbers', () {
    expect(formatCpf('52998224725'), '529.982.247-25');
    expect(formatBrazilianPhone('11987654321'), '(11) 98765-4321');
  });

  test('public team directory contains no private profile fields', () {
    final directoryEntry = TeamMember(
      uid: 'user-1',
      fullName: 'Ana Silva',
      qra: 'AL SD PM Ana',
      teamId: 'ALFA',
    ).toMap();

    expect(directoryEntry.keys, containsAll(['fullName', 'qra', 'teamId']));
    expect(directoryEntry.keys, hasLength(3));
    expect(directoryEntry.keys, isNot(contains('cpf')));
    expect(directoryEntry.keys, isNot(contains('email')));
    expect(directoryEntry.keys, isNot(contains('phone')));
  });
}
