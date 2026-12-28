import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../services/cached_load.dart';
import 'models/profile_details.dart';

/// Where My Profile loads and saves a student's contact details and
/// graduation: one `profileDetails/{uid}` document per account. Only
/// `MyProfileStore` uses it; screens never talk to Firestore.
///
/// The app uses [FirestoreProfileDetailsRepository]. Tests use
/// [FakeProfileDetailsRepository], so they never touch Firebase.
abstract class ProfileDetailsRepository {
  factory ProfileDetailsRepository() = FirestoreProfileDetailsRepository;

  /// The saved details of [uid], or empty details when nothing is saved
  /// yet. Offline it gives the copy saved on the phone. Throws a
  /// [ProfileDetailsException] when there is none, or loading is refused.
  Future<MyProfileData> load(String uid);

  /// Saves [details] as [uid]'s. Returns true when the server has them,
  /// false when there is no connection: then they are kept on the phone
  /// and sent later. Throws a [ProfileDetailsException] when the save is
  /// refused.
  Future<bool> save(String uid, MyProfileData details);
}

/// A problem a screen can show as it is, for example "You are not
/// allowed to save your details."
class ProfileDetailsException implements Exception {
  const ProfileDetailsException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirestoreProfileDetailsRepository implements ProfileDetailsRepository {
  FirestoreProfileDetailsRepository({this.firestore});

  /// Null means the app's Firestore, looked up on first use, so making
  /// the repository never touches Firebase.
  final FirebaseFirestore? firestore;

  /// How long a load or save waits for the server.
  static const offlineWait = Duration(seconds: 10);

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      (firestore ?? FirebaseFirestore.instance)
          .collection('profileDetails')
          .doc(uid);

  @override
  Future<MyProfileData> load(String uid) async {
    try {
      final snapshot = await loadOrCached(
        server: () => _doc(uid).get(const GetOptions(source: Source.server)),
        cache: () => _doc(uid).get(const GetOptions(source: Source.cache)),
        isOffline: (e) => e is FirebaseException && e.code == 'unavailable',
        limit: offlineWait,
      );
      return MyProfileData.fromMap(snapshot.data());
    } on TimeoutException {
      throw const ProfileDetailsException(
        "Couldn't load your details. Check your internet and try again.",
      );
    } on FirebaseException catch (e) {
      throw _problem(e, 'load your details');
    }
  }

  @override
  Future<bool> save(String uid, MyProfileData details) async {
    try {
      await _doc(uid).set(details.toMap()).timeout(offlineWait);
      return true;
    } on TimeoutException {
      return false;
    } on FirebaseException catch (e) {
      throw _problem(e, 'save your details');
    }
  }

  static ProfileDetailsException _problem(FirebaseException e, String action) =>
      ProfileDetailsException(switch (e.code) {
        'permission-denied' => 'You are not allowed to $action.',
        'unavailable' => "Couldn't $action. Check your internet and try again.",
        _ => "Couldn't $action. Please try again.",
      });
}

/// Keeps the details in memory. Tests use it so they never touch
/// Firebase.
class FakeProfileDetailsRepository implements ProfileDetailsRepository {
  FakeProfileDetailsRepository([Map<String, MyProfileData>? saved])
    : saved = {...?saved};

  /// The saved details, by uid.
  final Map<String, MyProfileData> saved;

  @override
  Future<MyProfileData> load(String uid) async =>
      saved[uid] ?? const MyProfileData();

  @override
  Future<bool> save(String uid, MyProfileData details) async {
    saved[uid] = details;
    return true;
  }
}
