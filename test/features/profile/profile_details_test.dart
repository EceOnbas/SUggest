import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/profile/models/profile_details.dart';
import 'package:suggest/features/profile/my_profile_screen.dart';
import 'package:suggest/features/profile/my_profile_store.dart';
import 'package:suggest/features/profile/profile_details_repository.dart';

import 'profile_test_data.dart';
import 'profile_test_utils.dart';

/// Contact details and graduation in `profileDetails/{uid}`. Everything
/// is in memory; nothing here touches Firebase.
void main() {
  group('MyProfileData', () {
    test('toMap writes the profileDetails fields', () {
      expect(ProfileTestData.showcaseDetails.toMap(), {
        'fullName': 'Deniz Yılmaz',
        'backupEmail': 'deniz.backup@gmail.com',
        'phone': '+90 532 555 0199',
        'graduated': false,
        'graduationYear': '2026',
      });
    });

    test('fromMap reads back what toMap wrote', () {
      const details = MyProfileData(
        fullName: 'Ada',
        phone: '+90 555 123 45 67',
        graduated: true,
        graduationYear: '2024',
      );
      expect(MyProfileData.fromMap(details.toMap()).toMap(), details.toMap());
    });

    test('a missing or broken document gives empty details', () {
      expect(
        MyProfileData.fromMap(null).toMap(),
        const MyProfileData().toMap(),
      );
      final broken = MyProfileData.fromMap({
        'fullName': 42,
        'phone': null,
        'graduated': 'yes',
        'graduationYear': '',
      });
      expect(broken.fullName, '');
      expect(broken.phone, '');
      expect(broken.graduated, isFalse);
      expect(broken.graduationYear, '2026');
    });
  });

  group('MyProfileStore', () {
    test('loads the signed-in uid once, and again for another uid', () async {
      final repository = _CountingRepository({
        'u1': const MyProfileData(fullName: 'Ada'),
      });
      final store = MyProfileStore(repository);
      store.loadFor('u1');
      expect(store.loading, isTrue);
      await pumpEventQueue();
      expect(store.details!.fullName, 'Ada');

      store.loadFor('u1');
      await pumpEventQueue();
      expect(repository.loads, 1);

      store.loadFor('u2');
      await pumpEventQueue();
      expect(store.details!.fullName, '');
      expect(repository.loads, 2);
    });

    test('no one signed in means empty details, without loading', () {
      final store = MyProfileStore(_CountingRepository());
      store.loadFor(null);
      expect(store.loading, isFalse);
      expect(store.details!.fullName, '');
    });

    test('a refused save puts the old details back', () async {
      final repository = FailingDetailsRepository({
        'u1': const MyProfileData(fullName: 'Ada'),
      });
      final store = MyProfileStore(repository)..loadFor('u1');
      await pumpEventQueue();
      repository.failSave = true;
      await expectLater(
        store.saveContact(fullName: 'Bob', backupEmail: '', phone: ''),
        throwsA(same(FailingDetailsRepository.saveProblem)),
      );
      expect(store.details!.fullName, 'Ada');
      expect(repository.saved['u1']!.fullName, 'Ada');
    });

    test('saving before the details load is refused', () async {
      final store = MyProfileStore(FailingDetailsRepository()..failLoad = true)
        ..loadFor('u1');
      await pumpEventQueue();
      expect(store.error, same(FailingDetailsRepository.loadProblem));
      await expectLater(
        store.saveGraduation(graduated: true, graduationYear: '2024'),
        throwsA(isA<ProfileDetailsException>()),
      );
    });
  });

  group('My Profile', () {
    testWidgets('edited contact details are saved for the uid', (tester) async {
      final auth = await openProfile(tester);
      await tapOn(tester, editAccountLink);
      await tester.enterText(fieldLabelled('Full Name (optional)'), 'Ada');
      await tapText(tester, 'Save Changes');
      expect(find.text('Account details updated successfully.'), findsOne);
      expect(testDetails.saved[auth.uid]!.fullName, 'Ada');
      // The other fields are kept.
      expect(testDetails.saved[auth.uid]!.phone, '+90 532 555 0199');
    });

    testWidgets('graduation is saved for the uid', (tester) async {
      final auth = await openProfile(tester);
      await tapOn(tester, editAcademicLink);
      await tapText(tester, 'Graduated');
      await pickFromDropdown(tester, 'Graduation Year', 'Class of 2024');
      await tapText(tester, 'Save Changes');
      expect(find.text('Graduated (Class of 2024)'), findsOneWidget);
      expect(testDetails.saved[auth.uid]!.graduated, isTrue);
      expect(testDetails.saved[auth.uid]!.graduationYear, '2024');
    });

    testWidgets('a failed load shows the error; Try again loads', (
      tester,
    ) async {
      final details = FailingDetailsRepository()..failLoad = true;
      await openProfile(tester, details: details);
      expect(find.text("Couldn't load your details"), findsOneWidget);
      expect(find.text('Deniz Yılmaz'), findsNothing);

      // Editing waits for the details, so it never saves empty fields.
      await tapOn(tester, editAccountLink);
      expect(find.text('Edit Account Details'), findsNothing);
      expect(
        find.text("Your details couldn't be loaded. Tap Try again first."),
        findsOneWidget,
      );

      details.failLoad = false;
      await tapText(tester, 'Try again');
      expect(find.text("Couldn't load your details"), findsNothing);
      expect(find.text('Deniz Yılmaz'), findsOneWidget);
    });

    testWidgets('a refused save shows the problem and keeps the old name', (
      tester,
    ) async {
      final details = FailingDetailsRepository();
      final auth = await openProfile(tester, details: details);
      details.failSave = true;
      await tapOn(tester, editAccountLink);
      await tester.enterText(fieldLabelled('Full Name (optional)'), 'Ada');
      await tapText(tester, 'Save Changes');
      expect(find.text(FailingDetailsRepository.saveProblem.message), findsOne);
      expect(find.text('Deniz Yılmaz'), findsOneWidget);
      expect(find.text('Ada'), findsNothing);
      expect(details.saved[auth.uid]!.fullName, 'Deniz Yılmaz');
    });

    testWidgets('saving offline keeps the change and says so', (tester) async {
      final details = OfflineDetailsRepository();
      final auth = await openProfile(tester, details: details);
      await tapOn(tester, editAccountLink);
      await tester.enterText(fieldLabelled('Full Name (optional)'), 'Ada');
      await tapText(tester, 'Save Changes');
      expect(find.text(MyProfileScreen.offlineMessage), findsOneWidget);
      expect(find.text('Ada'), findsOneWidget);
      expect(details.saved[auth.uid]!.fullName, 'Ada');
    });

    testWidgets('another account starts with empty details', (tester) async {
      await openProfile(tester, showcase: false);
      expect(find.text('Deniz Yılmaz'), findsNothing);
      expect(find.text('deniz.backup@gmail.com'), findsNothing);
    });
  });
}

/// Counts the loads, to check the store loads each uid once.
class _CountingRepository extends FakeProfileDetailsRepository {
  _CountingRepository([super.saved]);

  int loads = 0;

  @override
  Future<MyProfileData> load(String uid) {
    loads++;
    return super.load(uid);
  }
}
