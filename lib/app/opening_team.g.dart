// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'opening_team.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The address the app was started at: '/' on a phone, the page's on the
/// web.

@ProviderFor(startRoute)
final startRouteProvider = StartRouteProvider._();

/// The address the app was started at: '/' on a phone, the page's on the
/// web.

final class StartRouteProvider
    extends $FunctionalProvider<String, String, String>
    with $Provider<String> {
  /// The address the app was started at: '/' on a phone, the page's on the
  /// web.
  StartRouteProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'startRouteProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$startRouteHash();

  @$internal
  @override
  $ProviderElement<String> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String create(Ref ref) {
    return startRoute(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$startRouteHash() => r'76abc6b33b3e75dec8823b50fbf2749aeb20eab3';

/// Reads the team the app opens on, and its newest messages, along with my
/// memberships instead of after them. The chat used to wait in line: my
/// memberships, then the team, then its messages, each read from this
/// device's copy or, without one, a trip to the server.
///
/// Only a read, whose answer goes nowhere: Firestore shares one between
/// everyone asking the same thing, so the chat finds it done or on the way.
/// The chat's own state (`chatMessagesProvider`) isn't started here, since
/// that also sends texts left from an earlier run (CHAT-4), which waits
/// until the chat is really open. The rules answer as they always do, so
/// nobody reads a team they aren't on.
///
/// It lets go once the screens have had time to take over, or at once when
/// I turn out not to be on that team anymore.

@ProviderFor(warmOpeningTeam)
final warmOpeningTeamProvider = WarmOpeningTeamProvider._();

/// Reads the team the app opens on, and its newest messages, along with my
/// memberships instead of after them. The chat used to wait in line: my
/// memberships, then the team, then its messages, each read from this
/// device's copy or, without one, a trip to the server.
///
/// Only a read, whose answer goes nowhere: Firestore shares one between
/// everyone asking the same thing, so the chat finds it done or on the way.
/// The chat's own state (`chatMessagesProvider`) isn't started here, since
/// that also sends texts left from an earlier run (CHAT-4), which waits
/// until the chat is really open. The rules answer as they always do, so
/// nobody reads a team they aren't on.
///
/// It lets go once the screens have had time to take over, or at once when
/// I turn out not to be on that team anymore.

final class WarmOpeningTeamProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Reads the team the app opens on, and its newest messages, along with my
  /// memberships instead of after them. The chat used to wait in line: my
  /// memberships, then the team, then its messages, each read from this
  /// device's copy or, without one, a trip to the server.
  ///
  /// Only a read, whose answer goes nowhere: Firestore shares one between
  /// everyone asking the same thing, so the chat finds it done or on the way.
  /// The chat's own state (`chatMessagesProvider`) isn't started here, since
  /// that also sends texts left from an earlier run (CHAT-4), which waits
  /// until the chat is really open. The rules answer as they always do, so
  /// nobody reads a team they aren't on.
  ///
  /// It lets go once the screens have had time to take over, or at once when
  /// I turn out not to be on that team anymore.
  WarmOpeningTeamProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'warmOpeningTeamProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$warmOpeningTeamHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return warmOpeningTeam(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$warmOpeningTeamHash() => r'38dffb1b309ee8310ad480305438c1bc04d8e725';
