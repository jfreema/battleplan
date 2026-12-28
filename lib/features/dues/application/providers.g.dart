// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Overridden in app/providers.dart.

@ProviderFor(duesRepository)
final duesRepositoryProvider = DuesRepositoryProvider._();

/// Overridden in app/providers.dart.

final class DuesRepositoryProvider
    extends $FunctionalProvider<DuesRepository, DuesRepository, DuesRepository>
    with $Provider<DuesRepository> {
  /// Overridden in app/providers.dart.
  DuesRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'duesRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$duesRepositoryHash();

  @$internal
  @override
  $ProviderElement<DuesRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DuesRepository create(Ref ref) {
    return duesRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DuesRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DuesRepository>(value),
    );
  }
}

String _$duesRepositoryHash() => r'd9472d1702e7d0d016169120aa779a83fa21d35b';

/// The teams where I'm a Dues Admin (DUES-6), from my own records. Empty
/// while signed out.

@ProviderFor(myDuesAdminTeams)
final myDuesAdminTeamsProvider = MyDuesAdminTeamsProvider._();

/// The teams where I'm a Dues Admin (DUES-6), from my own records. Empty
/// while signed out.

final class MyDuesAdminTeamsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Set<GroupId>>,
          Set<GroupId>,
          Stream<Set<GroupId>>
        >
    with $FutureModifier<Set<GroupId>>, $StreamProvider<Set<GroupId>> {
  /// The teams where I'm a Dues Admin (DUES-6), from my own records. Empty
  /// while signed out.
  MyDuesAdminTeamsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myDuesAdminTeamsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myDuesAdminTeamsHash();

  @$internal
  @override
  $StreamProviderElement<Set<GroupId>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Set<GroupId>> create(Ref ref) {
    return myDuesAdminTeams(ref);
  }
}

String _$myDuesAdminTeamsHash() => r'dbf1f52bbe7c81a1f65fa081db61d85d12cf471b';

/// Whether I see and change every due on [groupId] (DUES-4, DUES-6): its
/// admins, the Dues Admins its owner makes, and super admins. A Dues
/// Admin's record counts only while they're on the team, as the rules
/// say.

@ProviderFor(canRunDues)
final canRunDuesProvider = CanRunDuesFamily._();

/// Whether I see and change every due on [groupId] (DUES-4, DUES-6): its
/// admins, the Dues Admins its owner makes, and super admins. A Dues
/// Admin's record counts only while they're on the team, as the rules
/// say.

final class CanRunDuesProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether I see and change every due on [groupId] (DUES-4, DUES-6): its
  /// admins, the Dues Admins its owner makes, and super admins. A Dues
  /// Admin's record counts only while they're on the team, as the rules
  /// say.
  CanRunDuesProvider._({
    required CanRunDuesFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'canRunDuesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$canRunDuesHash();

  @override
  String toString() {
    return r'canRunDuesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as GroupId;
    return canRunDues(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CanRunDuesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$canRunDuesHash() => r'efc7a475b749937252a896fc47ba9b2735d1e2f9';

/// Whether I see and change every due on [groupId] (DUES-4, DUES-6): its
/// admins, the Dues Admins its owner makes, and super admins. A Dues
/// Admin's record counts only while they're on the team, as the rules
/// say.

final class CanRunDuesFamily extends $Family
    with $FunctionalFamilyOverride<bool, GroupId> {
  CanRunDuesFamily._()
    : super(
        retry: null,
        name: r'canRunDuesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether I see and change every due on [groupId] (DUES-4, DUES-6): its
  /// admins, the Dues Admins its owner makes, and super admins. A Dues
  /// Admin's record counts only while they're on the team, as the rules
  /// say.

  CanRunDuesProvider call(GroupId groupId) =>
      CanRunDuesProvider._(argument: groupId, from: this);

  @override
  String toString() => r'canRunDuesProvider';
}

/// Whether I see the Dues Admins screen for [groupId] (DUES-6): its owner,
/// and super admins for support.

@ProviderFor(canManageDuesAdmins)
final canManageDuesAdminsProvider = CanManageDuesAdminsFamily._();

/// Whether I see the Dues Admins screen for [groupId] (DUES-6): its owner,
/// and super admins for support.

final class CanManageDuesAdminsProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether I see the Dues Admins screen for [groupId] (DUES-6): its owner,
  /// and super admins for support.
  CanManageDuesAdminsProvider._({
    required CanManageDuesAdminsFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'canManageDuesAdminsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$canManageDuesAdminsHash();

  @override
  String toString() {
    return r'canManageDuesAdminsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as GroupId;
    return canManageDuesAdmins(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CanManageDuesAdminsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$canManageDuesAdminsHash() =>
    r'fb6bf219aaa29e91df7849970c7d6f073d49d11e';

/// Whether I see the Dues Admins screen for [groupId] (DUES-6): its owner,
/// and super admins for support.

final class CanManageDuesAdminsFamily extends $Family
    with $FunctionalFamilyOverride<bool, GroupId> {
  CanManageDuesAdminsFamily._()
    : super(
        retry: null,
        name: r'canManageDuesAdminsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether I see the Dues Admins screen for [groupId] (DUES-6): its owner,
  /// and super admins for support.

  CanManageDuesAdminsProvider call(GroupId groupId) =>
      CanManageDuesAdminsProvider._(argument: groupId, from: this);

  @override
  String toString() => r'canManageDuesAdminsProvider';
}

/// The team's Dues Admins (DUES-6), for its owner.

@ProviderFor(duesAdmins)
final duesAdminsProvider = DuesAdminsFamily._();

/// The team's Dues Admins (DUES-6), for its owner.

final class DuesAdminsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<UserId>>,
          List<UserId>,
          Stream<List<UserId>>
        >
    with $FutureModifier<List<UserId>>, $StreamProvider<List<UserId>> {
  /// The team's Dues Admins (DUES-6), for its owner.
  DuesAdminsProvider._({
    required DuesAdminsFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'duesAdminsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$duesAdminsHash();

  @override
  String toString() {
    return r'duesAdminsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<UserId>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<UserId>> create(Ref ref) {
    final argument = this.argument as GroupId;
    return duesAdmins(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DuesAdminsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$duesAdminsHash() => r'52512a23e25b8bf082353156fb5f142833a7cf32';

/// The team's Dues Admins (DUES-6), for its owner.

final class DuesAdminsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<UserId>>, GroupId> {
  DuesAdminsFamily._()
    : super(
        retry: null,
        name: r'duesAdminsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The team's Dues Admins (DUES-6), for its owner.

  DuesAdminsProvider call(GroupId groupId) =>
      DuesAdminsProvider._(argument: groupId, from: this);

  @override
  String toString() => r'duesAdminsProvider';
}

/// The team's dues (admins, DUES-1).

@ProviderFor(teamDues)
final teamDuesProvider = TeamDuesFamily._();

/// The team's dues (admins, DUES-1).

final class TeamDuesProvider
    extends
        $FunctionalProvider<AsyncValue<List<Due>>, List<Due>, Stream<List<Due>>>
    with $FutureModifier<List<Due>>, $StreamProvider<List<Due>> {
  /// The team's dues (admins, DUES-1).
  TeamDuesProvider._({
    required TeamDuesFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'teamDuesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$teamDuesHash();

  @override
  String toString() {
    return r'teamDuesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<Due>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Due>> create(Ref ref) {
    final argument = this.argument as GroupId;
    return teamDues(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TeamDuesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$teamDuesHash() => r'1ff661cbfce263ba75fbac3420da758b03e52a23';

/// The team's dues (admins, DUES-1).

final class TeamDuesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<Due>>, GroupId> {
  TeamDuesFamily._()
    : super(
        retry: null,
        name: r'teamDuesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The team's dues (admins, DUES-1).

  TeamDuesProvider call(GroupId groupId) =>
      TeamDuesProvider._(argument: groupId, from: this);

  @override
  String toString() => r'teamDuesProvider';
}

/// Everyone's share of one due (admins, DUES-2).

@ProviderFor(dueCharges)
final dueChargesProvider = DueChargesFamily._();

/// Everyone's share of one due (admins, DUES-2).

final class DueChargesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DueCharge>>,
          List<DueCharge>,
          Stream<List<DueCharge>>
        >
    with $FutureModifier<List<DueCharge>>, $StreamProvider<List<DueCharge>> {
  /// Everyone's share of one due (admins, DUES-2).
  DueChargesProvider._({
    required DueChargesFamily super.from,
    required (GroupId, String) super.argument,
  }) : super(
         retry: null,
         name: r'dueChargesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dueChargesHash();

  @override
  String toString() {
    return r'dueChargesProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<List<DueCharge>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<DueCharge>> create(Ref ref) {
    final argument = this.argument as (GroupId, String);
    return dueCharges(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is DueChargesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dueChargesHash() => r'fc0961c9e56990c770184092751cea00b8454b4c';

/// Everyone's share of one due (admins, DUES-2).

final class DueChargesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<DueCharge>>, (GroupId, String)> {
  DueChargesFamily._()
    : super(
        retry: null,
        name: r'dueChargesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Everyone's share of one due (admins, DUES-2).

  DueChargesProvider call(GroupId groupId, String dueId) =>
      DueChargesProvider._(argument: (groupId, dueId), from: this);

  @override
  String toString() => r'dueChargesProvider';
}

/// Every share of every due on [groupId] (admins, DUES-5), for the totals
/// on Dues and Who owes what: each due's own shares ([dueCharges], the
/// same reads the due cards make), together. Loading until the dues and
/// every one's shares have loaded, and failing when any of them fails, so
/// a total is never shown short.

@ProviderFor(teamCharges)
final teamChargesProvider = TeamChargesFamily._();

/// Every share of every due on [groupId] (admins, DUES-5), for the totals
/// on Dues and Who owes what: each due's own shares ([dueCharges], the
/// same reads the due cards make), together. Loading until the dues and
/// every one's shares have loaded, and failing when any of them fails, so
/// a total is never shown short.

final class TeamChargesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DueCharge>>,
          AsyncValue<List<DueCharge>>,
          AsyncValue<List<DueCharge>>
        >
    with $Provider<AsyncValue<List<DueCharge>>> {
  /// Every share of every due on [groupId] (admins, DUES-5), for the totals
  /// on Dues and Who owes what: each due's own shares ([dueCharges], the
  /// same reads the due cards make), together. Loading until the dues and
  /// every one's shares have loaded, and failing when any of them fails, so
  /// a total is never shown short.
  TeamChargesProvider._({
    required TeamChargesFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'teamChargesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$teamChargesHash();

  @override
  String toString() {
    return r'teamChargesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<AsyncValue<List<DueCharge>>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<List<DueCharge>> create(Ref ref) {
    final argument = this.argument as GroupId;
    return teamCharges(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<List<DueCharge>> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<List<DueCharge>>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TeamChargesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$teamChargesHash() => r'71e58e03d4be74ab60f401ce9e910509476f2374';

/// Every share of every due on [groupId] (admins, DUES-5), for the totals
/// on Dues and Who owes what: each due's own shares ([dueCharges], the
/// same reads the due cards make), together. Loading until the dues and
/// every one's shares have loaded, and failing when any of them fails, so
/// a total is never shown short.

final class TeamChargesFamily extends $Family
    with $FunctionalFamilyOverride<AsyncValue<List<DueCharge>>, GroupId> {
  TeamChargesFamily._()
    : super(
        retry: null,
        name: r'teamChargesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Every share of every due on [groupId] (admins, DUES-5), for the totals
  /// on Dues and Who owes what: each due's own shares ([dueCharges], the
  /// same reads the due cards make), together. Loading until the dues and
  /// every one's shares have loaded, and failing when any of them fails, so
  /// a total is never shown short.

  TeamChargesProvider call(GroupId groupId) =>
      TeamChargesProvider._(argument: groupId, from: this);

  @override
  String toString() => r'teamChargesProvider';
}

/// Who I pay for on [groupId] (DUES-2): my players on a team, myself in a
/// group, the same people I answer RSVPs for ([participantsFor]). On a team
/// I'm also there myself, last, for any shares of mine from before it was
/// a group made a team (TEAM-14); there are none on other teams. Loading
/// until my membership, the team, and on a team its players and player
/// links have loaded, and failing when any of them fails, so nobody is told
/// they owe nothing before it's known whom they pay for.

@ProviderFor(myPayers)
final myPayersProvider = MyPayersFamily._();

/// Who I pay for on [groupId] (DUES-2): my players on a team, myself in a
/// group, the same people I answer RSVPs for ([participantsFor]). On a team
/// I'm also there myself, last, for any shares of mine from before it was
/// a group made a team (TEAM-14); there are none on other teams. Loading
/// until my membership, the team, and on a team its players and player
/// links have loaded, and failing when any of them fails, so nobody is told
/// they owe nothing before it's known whom they pay for.

final class MyPayersProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DuePayer>>,
          AsyncValue<List<DuePayer>>,
          AsyncValue<List<DuePayer>>
        >
    with $Provider<AsyncValue<List<DuePayer>>> {
  /// Who I pay for on [groupId] (DUES-2): my players on a team, myself in a
  /// group, the same people I answer RSVPs for ([participantsFor]). On a team
  /// I'm also there myself, last, for any shares of mine from before it was
  /// a group made a team (TEAM-14); there are none on other teams. Loading
  /// until my membership, the team, and on a team its players and player
  /// links have loaded, and failing when any of them fails, so nobody is told
  /// they owe nothing before it's known whom they pay for.
  MyPayersProvider._({
    required MyPayersFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'myPayersProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$myPayersHash();

  @override
  String toString() {
    return r'myPayersProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<AsyncValue<List<DuePayer>>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<List<DuePayer>> create(Ref ref) {
    final argument = this.argument as GroupId;
    return myPayers(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<List<DuePayer>> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<List<DuePayer>>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MyPayersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$myPayersHash() => r'6a9482245508d1578a5310df0c8873b06c1e6726';

/// Who I pay for on [groupId] (DUES-2): my players on a team, myself in a
/// group, the same people I answer RSVPs for ([participantsFor]). On a team
/// I'm also there myself, last, for any shares of mine from before it was
/// a group made a team (TEAM-14); there are none on other teams. Loading
/// until my membership, the team, and on a team its players and player
/// links have loaded, and failing when any of them fails, so nobody is told
/// they owe nothing before it's known whom they pay for.

final class MyPayersFamily extends $Family
    with $FunctionalFamilyOverride<AsyncValue<List<DuePayer>>, GroupId> {
  MyPayersFamily._()
    : super(
        retry: null,
        name: r'myPayersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Who I pay for on [groupId] (DUES-2): my players on a team, myself in a
  /// group, the same people I answer RSVPs for ([participantsFor]). On a team
  /// I'm also there myself, last, for any shares of mine from before it was
  /// a group made a team (TEAM-14); there are none on other teams. Loading
  /// until my membership, the team, and on a team its players and player
  /// links have loaded, and failing when any of them fails, so nobody is told
  /// they owe nothing before it's known whom they pay for.

  MyPayersProvider call(GroupId groupId) =>
      MyPayersProvider._(argument: groupId, from: this);

  @override
  String toString() => r'myPayersProvider';
}

/// What I owe on [groupId] (DUES-2): my own share, or my players'. Loading
/// until [myPayers] knows whom I pay for, and failing when it fails.

@ProviderFor(myCharges)
final myChargesProvider = MyChargesFamily._();

/// What I owe on [groupId] (DUES-2): my own share, or my players'. Loading
/// until [myPayers] knows whom I pay for, and failing when it fails.

final class MyChargesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DueCharge>>,
          List<DueCharge>,
          Stream<List<DueCharge>>
        >
    with $FutureModifier<List<DueCharge>>, $StreamProvider<List<DueCharge>> {
  /// What I owe on [groupId] (DUES-2): my own share, or my players'. Loading
  /// until [myPayers] knows whom I pay for, and failing when it fails.
  MyChargesProvider._({
    required MyChargesFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'myChargesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$myChargesHash();

  @override
  String toString() {
    return r'myChargesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<DueCharge>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<DueCharge>> create(Ref ref) {
    final argument = this.argument as GroupId;
    return myCharges(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MyChargesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$myChargesHash() => r'734167afafbcd6bfd1de4d7461dff96e0c5bcd74';

/// What I owe on [groupId] (DUES-2): my own share, or my players'. Loading
/// until [myPayers] knows whom I pay for, and failing when it fails.

final class MyChargesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<DueCharge>>, GroupId> {
  MyChargesFamily._()
    : super(
        retry: null,
        name: r'myChargesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What I owe on [groupId] (DUES-2): my own share, or my players'. Loading
  /// until [myPayers] knows whom I pay for, and failing when it fails.

  MyChargesProvider call(GroupId groupId) =>
      MyChargesProvider._(argument: groupId, from: this);

  @override
  String toString() => r'myChargesProvider';
}

/// Whom someone else on [groupId] pays for, for See as a family (DUES-8,
/// #237), worked out as my own are ([myPayers]), so the page is the one they
/// have: a member's players (in a group, the member), or with [type] a
/// player, just that player, whose family isn't on the app yet. Empty for
/// someone who's no longer there.

@ProviderFor(viewedPayers)
final viewedPayersProvider = ViewedPayersFamily._();

/// Whom someone else on [groupId] pays for, for See as a family (DUES-8,
/// #237), worked out as my own are ([myPayers]), so the page is the one they
/// have: a member's players (in a group, the member), or with [type] a
/// player, just that player, whose family isn't on the app yet. Empty for
/// someone who's no longer there.

final class ViewedPayersProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DuePayer>>,
          AsyncValue<List<DuePayer>>,
          AsyncValue<List<DuePayer>>
        >
    with $Provider<AsyncValue<List<DuePayer>>> {
  /// Whom someone else on [groupId] pays for, for See as a family (DUES-8,
  /// #237), worked out as my own are ([myPayers]), so the page is the one they
  /// have: a member's players (in a group, the member), or with [type] a
  /// player, just that player, whose family isn't on the app yet. Empty for
  /// someone who's no longer there.
  ViewedPayersProvider._({
    required ViewedPayersFamily super.from,
    required (GroupId, ParticipantType, String) super.argument,
  }) : super(
         retry: null,
         name: r'viewedPayersProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$viewedPayersHash();

  @override
  String toString() {
    return r'viewedPayersProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<AsyncValue<List<DuePayer>>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<List<DuePayer>> create(Ref ref) {
    final argument = this.argument as (GroupId, ParticipantType, String);
    return viewedPayers(ref, argument.$1, argument.$2, argument.$3);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<List<DuePayer>> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<List<DuePayer>>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ViewedPayersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$viewedPayersHash() => r'fbfc712c2212176331553a9a6ec4cb8021e81a75';

/// Whom someone else on [groupId] pays for, for See as a family (DUES-8,
/// #237), worked out as my own are ([myPayers]), so the page is the one they
/// have: a member's players (in a group, the member), or with [type] a
/// player, just that player, whose family isn't on the app yet. Empty for
/// someone who's no longer there.

final class ViewedPayersFamily extends $Family
    with
        $FunctionalFamilyOverride<
          AsyncValue<List<DuePayer>>,
          (GroupId, ParticipantType, String)
        > {
  ViewedPayersFamily._()
    : super(
        retry: null,
        name: r'viewedPayersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whom someone else on [groupId] pays for, for See as a family (DUES-8,
  /// #237), worked out as my own are ([myPayers]), so the page is the one they
  /// have: a member's players (in a group, the member), or with [type] a
  /// player, just that player, whose family isn't on the app yet. Empty for
  /// someone who's no longer there.

  ViewedPayersProvider call(GroupId groupId, ParticipantType type, String id) =>
      ViewedPayersProvider._(argument: (groupId, type, id), from: this);

  @override
  String toString() => r'viewedPayersProvider';
}

/// What someone else on [groupId] owes, for See as a family ([viewedPayers]).
/// Only for whoever runs the dues: the rules refuse anyone else (DUES-4).

@ProviderFor(viewedCharges)
final viewedChargesProvider = ViewedChargesFamily._();

/// What someone else on [groupId] owes, for See as a family ([viewedPayers]).
/// Only for whoever runs the dues: the rules refuse anyone else (DUES-4).

final class ViewedChargesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DueCharge>>,
          List<DueCharge>,
          Stream<List<DueCharge>>
        >
    with $FutureModifier<List<DueCharge>>, $StreamProvider<List<DueCharge>> {
  /// What someone else on [groupId] owes, for See as a family ([viewedPayers]).
  /// Only for whoever runs the dues: the rules refuse anyone else (DUES-4).
  ViewedChargesProvider._({
    required ViewedChargesFamily super.from,
    required (GroupId, ParticipantType, String) super.argument,
  }) : super(
         retry: null,
         name: r'viewedChargesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$viewedChargesHash();

  @override
  String toString() {
    return r'viewedChargesProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<List<DueCharge>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<DueCharge>> create(Ref ref) {
    final argument = this.argument as (GroupId, ParticipantType, String);
    return viewedCharges(ref, argument.$1, argument.$2, argument.$3);
  }

  @override
  bool operator ==(Object other) {
    return other is ViewedChargesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$viewedChargesHash() => r'7a2a533d5943e9fb48c4b3d4e6b16d676c236f5f';

/// What someone else on [groupId] owes, for See as a family ([viewedPayers]).
/// Only for whoever runs the dues: the rules refuse anyone else (DUES-4).

final class ViewedChargesFamily extends $Family
    with
        $FunctionalFamilyOverride<
          Stream<List<DueCharge>>,
          (GroupId, ParticipantType, String)
        > {
  ViewedChargesFamily._()
    : super(
        retry: null,
        name: r'viewedChargesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What someone else on [groupId] owes, for See as a family ([viewedPayers]).
  /// Only for whoever runs the dues: the rules refuse anyone else (DUES-4).

  ViewedChargesProvider call(
    GroupId groupId,
    ParticipantType type,
    String id,
  ) => ViewedChargesProvider._(argument: (groupId, type, id), from: this);

  @override
  String toString() => r'viewedChargesProvider';
}

/// How to pay the team (DUES-3).

@ProviderFor(duesPayments)
final duesPaymentsProvider = DuesPaymentsFamily._();

/// How to pay the team (DUES-3).

final class DuesPaymentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<DuesPayments>,
          DuesPayments,
          Stream<DuesPayments>
        >
    with $FutureModifier<DuesPayments>, $StreamProvider<DuesPayments> {
  /// How to pay the team (DUES-3).
  DuesPaymentsProvider._({
    required DuesPaymentsFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'duesPaymentsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$duesPaymentsHash();

  @override
  String toString() {
    return r'duesPaymentsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<DuesPayments> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<DuesPayments> create(Ref ref) {
    final argument = this.argument as GroupId;
    return duesPayments(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DuesPaymentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$duesPaymentsHash() => r'377839e9d302ccdad11184b7d8da732cff8a0ac6';

/// How to pay the team (DUES-3).

final class DuesPaymentsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<DuesPayments>, GroupId> {
  DuesPaymentsFamily._()
    : super(
        retry: null,
        name: r'duesPaymentsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// How to pay the team (DUES-3).

  DuesPaymentsProvider call(GroupId groupId) =>
      DuesPaymentsProvider._(argument: groupId, from: this);

  @override
  String toString() => r'duesPaymentsProvider';
}

/// Whether Add to ledger is checked on [groupId]'s dues share sheets
/// (LEDGER-5): checked to start, and unchecked from then on, on this
/// device, once someone unchecks it there.

@ProviderFor(DuesAddToLedger)
final duesAddToLedgerProvider = DuesAddToLedgerFamily._();

/// Whether Add to ledger is checked on [groupId]'s dues share sheets
/// (LEDGER-5): checked to start, and unchecked from then on, on this
/// device, once someone unchecks it there.
final class DuesAddToLedgerProvider
    extends $NotifierProvider<DuesAddToLedger, bool> {
  /// Whether Add to ledger is checked on [groupId]'s dues share sheets
  /// (LEDGER-5): checked to start, and unchecked from then on, on this
  /// device, once someone unchecks it there.
  DuesAddToLedgerProvider._({
    required DuesAddToLedgerFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'duesAddToLedgerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$duesAddToLedgerHash();

  @override
  String toString() {
    return r'duesAddToLedgerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  DuesAddToLedger create() => DuesAddToLedger();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DuesAddToLedgerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$duesAddToLedgerHash() => r'214b4c601bdae9a7ce3a615590ac8f9fce523ad1';

/// Whether Add to ledger is checked on [groupId]'s dues share sheets
/// (LEDGER-5): checked to start, and unchecked from then on, on this
/// device, once someone unchecks it there.

final class DuesAddToLedgerFamily extends $Family
    with $ClassFamilyOverride<DuesAddToLedger, bool, bool, bool, GroupId> {
  DuesAddToLedgerFamily._()
    : super(
        retry: null,
        name: r'duesAddToLedgerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether Add to ledger is checked on [groupId]'s dues share sheets
  /// (LEDGER-5): checked to start, and unchecked from then on, on this
  /// device, once someone unchecks it there.

  DuesAddToLedgerProvider call(GroupId groupId) =>
      DuesAddToLedgerProvider._(argument: groupId, from: this);

  @override
  String toString() => r'duesAddToLedgerProvider';
}

/// Whether Add to ledger is checked on [groupId]'s dues share sheets
/// (LEDGER-5): checked to start, and unchecked from then on, on this
/// device, once someone unchecks it there.

abstract class _$DuesAddToLedger extends $Notifier<bool> {
  late final _$args = ref.$arg as GroupId;
  GroupId get groupId => _$args;

  bool build(GroupId groupId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
