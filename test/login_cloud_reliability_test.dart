import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:med_ai/core/api/api_client.dart';
import 'package:med_ai/core/config/api_config.dart';
import 'package:med_ai/core/errors/app_exception.dart';
import 'package:med_ai/models/user_profile.dart';
import 'package:med_ai/repositories/auth_repository.dart';
import 'package:med_ai/screens/auth/login_page.dart';
import 'package:med_ai/services/profile_draft_store.dart';

String makeToken(String id) =>
    'header.${base64UrlEncode(utf8.encode(jsonEncode({'sub': id, 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600})))}.sig';

Map<String, dynamic> makeUser(String id, {bool complete = false}) => {
  '_id': id,
  'email': '$id@medguard.test',
  'fullName': 'Patient $id',
  'profileCompleted': complete,
};

http.Response jsonResp(Map<String, dynamic> body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient().resetForTesting();
  });

  group('MEDGUARD Login & Cloud Connection Reliability Tests', () {
    test('1. Login succeeds when backend is ready', () async {
      final repo = AuthRepository();
      await http.runWithClient(() async {
        final session = await repo.signIn('patient@medguard.test', 'Password123!');
        expect(session.userId, 'u100');
        expect(session.token, isNotEmpty);
        expect(session.email, 'patient@medguard.test');
      }, () => MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          final body = jsonDecode(req.body);
          if (body['email'] == 'patient@medguard.test' && body['password'] == 'Password123!') {
            return jsonResp({
              'success': true,
              'token': makeToken('u100'),
              'user': makeUser('u100'),
              'profileCompleted': false,
            });
          }
        }
        return jsonResp({'message': 'Invalid email or password.'}, 401);
      }));
    });

    test('2. Login recovers appropriately from a temporary 503 (cold start retry)', () async {
      final repo = AuthRepository();
      int callCount = 0;
      await http.runWithClient(() async {
        final session = await repo.signIn('patient@medguard.test', 'Password123!');
        expect(session.userId, 'u100');
        expect(callCount, 2); // First 503, second 200
      }, () => MockClient((req) async {
        callCount++;
        if (callCount == 1) {
          return jsonResp({
            'success': false,
            'message': 'Database is connecting to MongoDB Atlas.',
          }, 503);
        }
        return jsonResp({
          'success': true,
          'token': makeToken('u100'),
          'user': makeUser('u100'),
          'profileCompleted': false,
        });
      }));
    });

    test('3. Login handles exhaustion of 503 without crashing or freezing', () async {
      final repo = AuthRepository();
      await http.runWithClient(() async {
        await expectLater(
          repo.signIn('patient@medguard.test', 'Password123!'),
          throwsA(isA<ServerUnavailableException>()),
        );
      }, () => MockClient((req) async {
        return jsonResp({
          'success': false,
          'message': 'Database is connecting to MongoDB Atlas.',
        }, 503);
      }));
    });

    test('4. Invalid credentials immediately return AuthenticationException without retries', () async {
      final repo = AuthRepository();
      int callCount = 0;
      await http.runWithClient(() async {
        try {
          await repo.signIn('unknown@medguard.test', 'WrongPass!');
          fail('Should throw AuthenticationException');
        } catch (e) {
          expect(e, isA<AuthenticationException>());
          expect((e as AuthenticationException).message, 'Invalid email or password.');
        }
        expect(callCount, 1); // 401 must never be retried
      }, () => MockClient((req) async {
        callCount++;
        return jsonResp({'success': false, 'message': 'Invalid email or password.'}, 401);
      }));
    });

    test('5. A 500/503 temporary error does NOT destroy an existing valid session', () async {
      final api = ApiClient();
      await api.saveAuthSession(makeToken('persisted_user'), makeUser('persisted_user'));

      await http.runWithClient(() async {
        await expectLater(
          api.get('/users/me'),
          throwsA(isA<ServerUnavailableException>()),
        );
      }, () => MockClient((req) async => jsonResp({'message': 'Server cold start'}, 503)));

      // Session must remain intact
      expect(await api.getToken(), isNotNull);
      expect((await api.getStoredUser())?['_id'], 'persisted_user');
    });

    test('6. A 401 on protected endpoint invalidates token without discarding draft', () async {
      final api = ApiClient();
      await api.saveAuthSession(makeToken('draft_owner'), makeUser('draft_owner'));
      await ProfileDraftStore.save('draft_owner', UserProfile(
        name: 'Draft User',
        dateOfBirth: DateTime(1995),
        gender: 'Female',
        bloodGroup: 'B+',
        height: '168',
        weight: '62',
        allergies: 'Penicillin',
        existingConditions: '',
        currentMedications: '',
        emergencyContactName: 'Contact',
        emergencyCountryCode: '+91',
        emergencyPhone: '9876543210',
      ));

      await http.runWithClient(() async {
        await expectLater(
          api.get('/users/me'),
          throwsA(isA<AuthenticationException>()),
        );
      }, () => MockClient((req) async => jsonResp({'message': 'Session expired'}, 401)));

      // Token cleared
      expect(await api.getToken(), isNull);
      // Draft preserved for draft_owner
      final savedDraft = await ProfileDraftStore.read('draft_owner');
      expect(savedDraft?.allergies, 'Penicillin');
    });

    test('7. ApiConfig defaults to production Render cloud backend', () {
      expect(ApiConfig.baseUrl, 'https://medguard-cqmw.onrender.com');
      expect(ApiConfig.apiUrl, 'https://medguard-cqmw.onrender.com/api');
      expect(ApiConfig.isProduction, isTrue);
    });

    testWidgets('8. LoginPage renders single emergency card button without duplicate', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: LoginPage()),
        ),
      );
      await tester.pump();

      // Find emergency card unlock buttons
      final emergencyButtons = find.widgetWithText(OutlinedButton, 'Unlock emergency card');
      expect(emergencyButtons, findsOneWidget);

      // Verify the previous duplicate text button is gone
      final duplicateTextButtons = find.text('Unlock an encrypted emergency card');
      expect(duplicateTextButtons, findsNothing);
    });

    test('9. Registration with duplicate email returns ValidationException', () async {
      final repo = AuthRepository();
      await http.runWithClient(() async {
        try {
          await repo.signUp(
            name: 'Duplicate Patient',
            email: 'existing@medguard.test',
            password: 'Password123!',
          );
          fail('Should throw ValidationException');
        } catch (e) {
          expect(e, isA<ValidationException>());
          expect((e as ValidationException).message, 'A user with this email already exists.');
        }
      }, () => MockClient((req) async {
        expect(req.url.path, endsWith('/auth/register'));
        return jsonResp({
          'success': false,
          'message': 'A user with this email already exists.',
        }, 400);
      }));
    });

    test('10. Registration succeeds and establishes valid session', () async {
      final repo = AuthRepository();
      await http.runWithClient(() async {
        final session = await repo.signUp(
          name: 'New Patient',
          email: 'newpatient@medguard.test',
          password: 'Password123!',
        );
        expect(session.userId, 'u200');
        expect(session.email, 'newpatient@medguard.test');
        expect(session.token, isNotEmpty);
      }, () => MockClient((req) async {
        expect(req.url.path, endsWith('/auth/register'));
        return jsonResp({
          'success': true,
          'message': 'Registration successful.',
          'token': makeToken('u200'),
          'user': makeUser('u200'),
          'profileCompleted': false,
        }, 201);
      }));
    });
  });
}
