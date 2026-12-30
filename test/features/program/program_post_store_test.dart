import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/program/program_post_repository.dart';
import 'package:suggest/features/program/program_post_store.dart';
import 'package:suggest/features/program/program_repository.dart';

void main() {
  Future<bool> addPost(ProgramPostStore store) => store.add(
    programName: 'Computer Science and Engineering',
    topic: 'Advice',
    text: 'Start the projects early this term.',
    term: 'Fall 2026',
    uid: 'student',
  );

  test('a post shared offline is listed but reported as waiting', () async {
    final repository = FakeProgramPostRepository()..online = false;
    final store = ProgramPostStore(
      posts: repository,
      programs: FakeProgramRepository(),
    );
    addTearDown(store.dispose);
    store.start();

    expect(await addPost(store), isFalse);
    await pumpEventQueue();
    expect(store.all.single.text, 'Start the projects early this term.');

    // With a connection the same call reports success.
    repository.online = true;
    expect(await addPost(store), isTrue);
  });
}
