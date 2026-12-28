import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/profile/models/profile_details.dart';
import 'package:suggest/features/profile/my_profile_store.dart';

import 'profile_test_utils.dart';

/// Loading the profile details again when the connection is back.
void main() {
  late FailingDetailsRepository repository;
  late MyProfileStore store;

  setUp(() async {
    repository = FailingDetailsRepository({
      'u1': const MyProfileData(fullName: 'Old name'),
    });
    store = MyProfileStore(repository)..loadFor('u1');
    await pumpEventQueue();
  });

  test('refresh brings the newest details', () async {
    repository.saved['u1'] = const MyProfileData(fullName: 'New name');
    store.refresh();
    expect(store.details!.fullName, 'Old name', reason: 'no loading flash');
    await pumpEventQueue();
    expect(store.details!.fullName, 'New name');
  });

  test('a failed refresh keeps the details on screen', () async {
    repository.failLoad = true;
    store.refresh();
    await pumpEventQueue();
    expect(store.details!.fullName, 'Old name');
    expect(store.error, isNull);
  });

  test('a refresh never undoes a change made meanwhile', () async {
    store.refresh();
    await store.saveContact(fullName: 'Edited', backupEmail: '', phone: '');
    await pumpEventQueue();
    expect(store.details!.fullName, 'Edited');
  });
}
