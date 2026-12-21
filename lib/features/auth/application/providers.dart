import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/features/auth/domain/app_open.dart';
import 'package:battleplan/features/auth/domain/auth_repository.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/auth/domain/user_profile.dart';
import 'package:battleplan/features/auth/domain/user_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Which app this is (#169): its platform, version and build. Overridden
/// in app/providers.dart, since features can't import app/ (ARCH §5.2).
@Riverpod(keepAlive: true)
AppRelease thisApp(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// The signed-in user, or null. The router and most screens watch this.
@Riverpod(keepAlive: true)
Stream<AuthUser?> authUser(Ref ref) =>
    ref.watch(authRepositoryProvider).watchUser();

/// Overridden in app/providers.dart.
@Riverpod(keepAlive: true)
UserRepository userRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// The signed-in person's BattlePlan profile. Creating it at first sign-in
/// is idempotent, so it's requested whenever the signed-in user changes.
/// When the server turns the sign-in away, because a super admin turned
/// off new accounts or this way of signing in (#206), [TurnedAwaySignIn]
/// says which, and `sessionRevocationWatcher` signs out.
@Riverpod(keepAlive: true)
Stream<UserProfile?> myProfile(Ref ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value(null);
  final repo = ref.watch(userRepositoryProvider);
  final turnedAway = ref.read(turnedAwaySignInProvider.notifier);
  // Fire and forget: the stream below emits once the profile exists.
  repo
      .ensureProfile()
      .then<void>(
        (_) {},
        onError: (Object e) {
          if (e is SwitchedOff) turnedAway.set(e.which);
        },
      )
      .ignore();
  return repo.watchProfile(user.uid);
}

/// The kill switch that turned the last sign-in away (#206): new accounts,
/// or signing in with Google, Apple or email, turned off for now. The
/// sign-in screens say so until the next try.
@Riverpod(keepAlive: true)
class TurnedAwaySignIn extends _$TurnedAwaySignIn {
  @override
  KillSwitch? build() => null;

  // ignore: use_setters_to_change_properties, Riverpod notifiers expose methods.
  void set(KillSwitch? which) => state = which;
}

/// A URL for the signed-in person's profile photo, or null.
@riverpod
Future<String?> myPhotoUrl(Ref ref) async {
  final path = ref.watch(myProfileProvider).value?.photoPath;
  if (path == null) return null;
  return await ref.watch(userRepositoryProvider).photoUrl(path);
}
