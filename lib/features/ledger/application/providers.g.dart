// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Overridden in app/providers.dart.

@ProviderFor(ledgerRepository)
final ledgerRepositoryProvider = LedgerRepositoryProvider._();

/// Overridden in app/providers.dart.

final class LedgerRepositoryProvider
    extends
        $FunctionalProvider<
          LedgerRepository,
          LedgerRepository,
          LedgerRepository
        >
    with $Provider<LedgerRepository> {
  /// Overridden in app/providers.dart.
  LedgerRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ledgerRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ledgerRepositoryHash();

  @$internal
  @override
  $ProviderElement<LedgerRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LedgerRepository create(Ref ref) {
    return ledgerRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerRepository>(value),
    );
  }
}

String _$ledgerRepositoryHash() => r'7e916d95e1b6331fbc1d80a4e70e59c95deca2fe';

/// The teams where I'm a treasurer, and at what level (LEDGER-2), from my
/// own records. Empty while signed out.

@ProviderFor(myLedgerRecords)
final myLedgerRecordsProvider = MyLedgerRecordsProvider._();

/// The teams where I'm a treasurer, and at what level (LEDGER-2), from my
/// own records. Empty while signed out.

final class MyLedgerRecordsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<GroupId, LedgerLevel>>,
          Map<GroupId, LedgerLevel>,
          Stream<Map<GroupId, LedgerLevel>>
        >
    with
        $FutureModifier<Map<GroupId, LedgerLevel>>,
        $StreamProvider<Map<GroupId, LedgerLevel>> {
  /// The teams where I'm a treasurer, and at what level (LEDGER-2), from my
  /// own records. Empty while signed out.
  MyLedgerRecordsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myLedgerRecordsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myLedgerRecordsHash();

  @$internal
  @override
  $StreamProviderElement<Map<GroupId, LedgerLevel>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<GroupId, LedgerLevel>> create(Ref ref) {
    return myLedgerRecords(ref);
  }
}

String _$myLedgerRecordsHash() => r'17dd194b15d4f4584fc4442280f097871f5bccb3';

/// What I may do with [groupId]'s ledger (LEDGER-2): read and write as its
/// owner, as my treasurer record says, or read as a super admin; null when
/// I can't see it, while the team's ledger is turned off (TEAM-17), in a
/// direct conversation, or until my records load. So off, there's no
/// Ledger button and no Add to ledger in Dues, and the records stay.

@ProviderFor(myLedgerLevel)
final myLedgerLevelProvider = MyLedgerLevelFamily._();

/// What I may do with [groupId]'s ledger (LEDGER-2): read and write as its
/// owner, as my treasurer record says, or read as a super admin; null when
/// I can't see it, while the team's ledger is turned off (TEAM-17), in a
/// direct conversation, or until my records load. So off, there's no
/// Ledger button and no Add to ledger in Dues, and the records stay.

final class MyLedgerLevelProvider
    extends $FunctionalProvider<LedgerLevel?, LedgerLevel?, LedgerLevel?>
    with $Provider<LedgerLevel?> {
  /// What I may do with [groupId]'s ledger (LEDGER-2): read and write as its
  /// owner, as my treasurer record says, or read as a super admin; null when
  /// I can't see it, while the team's ledger is turned off (TEAM-17), in a
  /// direct conversation, or until my records load. So off, there's no
  /// Ledger button and no Add to ledger in Dues, and the records stay.
  MyLedgerLevelProvider._({
    required MyLedgerLevelFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'myLedgerLevelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$myLedgerLevelHash();

  @override
  String toString() {
    return r'myLedgerLevelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<LedgerLevel?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LedgerLevel? create(Ref ref) {
    final argument = this.argument as GroupId;
    return myLedgerLevel(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerLevel? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerLevel?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MyLedgerLevelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$myLedgerLevelHash() => r'96f567b97ad8c9067b84f2794bf20dae1b998e33';

/// What I may do with [groupId]'s ledger (LEDGER-2): read and write as its
/// owner, as my treasurer record says, or read as a super admin; null when
/// I can't see it, while the team's ledger is turned off (TEAM-17), in a
/// direct conversation, or until my records load. So off, there's no
/// Ledger button and no Add to ledger in Dues, and the records stay.

final class MyLedgerLevelFamily extends $Family
    with $FunctionalFamilyOverride<LedgerLevel?, GroupId> {
  MyLedgerLevelFamily._()
    : super(
        retry: null,
        name: r'myLedgerLevelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What I may do with [groupId]'s ledger (LEDGER-2): read and write as its
  /// owner, as my treasurer record says, or read as a super admin; null when
  /// I can't see it, while the team's ledger is turned off (TEAM-17), in a
  /// direct conversation, or until my records load. So off, there's no
  /// Ledger button and no Add to ledger in Dues, and the records stay.

  MyLedgerLevelProvider call(GroupId groupId) =>
      MyLedgerLevelProvider._(argument: groupId, from: this);

  @override
  String toString() => r'myLedgerLevelProvider';
}

/// Whether I add, edit, and remove lines on [groupId] (LEDGER-3): its owner
/// and Read and write treasurers, while the team is open (TEAM-9).

@ProviderFor(canWriteLedger)
final canWriteLedgerProvider = CanWriteLedgerFamily._();

/// Whether I add, edit, and remove lines on [groupId] (LEDGER-3): its owner
/// and Read and write treasurers, while the team is open (TEAM-9).

final class CanWriteLedgerProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether I add, edit, and remove lines on [groupId] (LEDGER-3): its owner
  /// and Read and write treasurers, while the team is open (TEAM-9).
  CanWriteLedgerProvider._({
    required CanWriteLedgerFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'canWriteLedgerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$canWriteLedgerHash();

  @override
  String toString() {
    return r'canWriteLedgerProvider'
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
    return canWriteLedger(ref, argument);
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
    return other is CanWriteLedgerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$canWriteLedgerHash() => r'33b6987b663e1786e6c0eb5f00df58d2317af5f1';

/// Whether I add, edit, and remove lines on [groupId] (LEDGER-3): its owner
/// and Read and write treasurers, while the team is open (TEAM-9).

final class CanWriteLedgerFamily extends $Family
    with $FunctionalFamilyOverride<bool, GroupId> {
  CanWriteLedgerFamily._()
    : super(
        retry: null,
        name: r'canWriteLedgerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether I add, edit, and remove lines on [groupId] (LEDGER-3): its owner
  /// and Read and write treasurers, while the team is open (TEAM-9).

  CanWriteLedgerProvider call(GroupId groupId) =>
      CanWriteLedgerProvider._(argument: groupId, from: this);

  @override
  String toString() => r'canWriteLedgerProvider';
}

/// Whether I see the Treasurers screen for [groupId] (LEDGER-2): its owner,
/// and super admins for support.

@ProviderFor(canManageTreasurers)
final canManageTreasurersProvider = CanManageTreasurersFamily._();

/// Whether I see the Treasurers screen for [groupId] (LEDGER-2): its owner,
/// and super admins for support.

final class CanManageTreasurersProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether I see the Treasurers screen for [groupId] (LEDGER-2): its owner,
  /// and super admins for support.
  CanManageTreasurersProvider._({
    required CanManageTreasurersFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'canManageTreasurersProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$canManageTreasurersHash();

  @override
  String toString() {
    return r'canManageTreasurersProvider'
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
    return canManageTreasurers(ref, argument);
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
    return other is CanManageTreasurersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$canManageTreasurersHash() =>
    r'e177d3dcbebbfe89897b98accff76bef0ad72ecb';

/// Whether I see the Treasurers screen for [groupId] (LEDGER-2): its owner,
/// and super admins for support.

final class CanManageTreasurersFamily extends $Family
    with $FunctionalFamilyOverride<bool, GroupId> {
  CanManageTreasurersFamily._()
    : super(
        retry: null,
        name: r'canManageTreasurersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether I see the Treasurers screen for [groupId] (LEDGER-2): its owner,
  /// and super admins for support.

  CanManageTreasurersProvider call(GroupId groupId) =>
      CanManageTreasurersProvider._(argument: groupId, from: this);

  @override
  String toString() => r'canManageTreasurersProvider';
}

/// The team's treasurers (LEDGER-2), for the owner.

@ProviderFor(ledgerTreasurers)
final ledgerTreasurersProvider = LedgerTreasurersFamily._();

/// The team's treasurers (LEDGER-2), for the owner.

final class LedgerTreasurersProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LedgerTreasurer>>,
          List<LedgerTreasurer>,
          Stream<List<LedgerTreasurer>>
        >
    with
        $FutureModifier<List<LedgerTreasurer>>,
        $StreamProvider<List<LedgerTreasurer>> {
  /// The team's treasurers (LEDGER-2), for the owner.
  LedgerTreasurersProvider._({
    required LedgerTreasurersFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'ledgerTreasurersProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ledgerTreasurersHash();

  @override
  String toString() {
    return r'ledgerTreasurersProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<LedgerTreasurer>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<LedgerTreasurer>> create(Ref ref) {
    final argument = this.argument as GroupId;
    return ledgerTreasurers(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerTreasurersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ledgerTreasurersHash() => r'2aac12b8a5126f38849acf0a3ec3c69f92fae4e3';

/// The team's treasurers (LEDGER-2), for the owner.

final class LedgerTreasurersFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<LedgerTreasurer>>, GroupId> {
  LedgerTreasurersFamily._()
    : super(
        retry: null,
        name: r'ledgerTreasurersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The team's treasurers (LEDGER-2), for the owner.

  LedgerTreasurersProvider call(GroupId groupId) =>
      LedgerTreasurersProvider._(argument: groupId, from: this);

  @override
  String toString() => r'ledgerTreasurersProvider';
}

/// The balance, money in, and money out (LEDGER-1).

@ProviderFor(ledgerSummary)
final ledgerSummaryProvider = LedgerSummaryFamily._();

/// The balance, money in, and money out (LEDGER-1).

final class LedgerSummaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<LedgerSummary?>,
          LedgerSummary?,
          Stream<LedgerSummary?>
        >
    with $FutureModifier<LedgerSummary?>, $StreamProvider<LedgerSummary?> {
  /// The balance, money in, and money out (LEDGER-1).
  LedgerSummaryProvider._({
    required LedgerSummaryFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'ledgerSummaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ledgerSummaryHash();

  @override
  String toString() {
    return r'ledgerSummaryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<LedgerSummary?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<LedgerSummary?> create(Ref ref) {
    final argument = this.argument as GroupId;
    return ledgerSummary(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerSummaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ledgerSummaryHash() => r'23ae8a53e7855861507d09c4f100ff99710e504c';

/// The balance, money in, and money out (LEDGER-1).

final class LedgerSummaryFamily extends $Family
    with $FunctionalFamilyOverride<Stream<LedgerSummary?>, GroupId> {
  LedgerSummaryFamily._()
    : super(
        retry: null,
        name: r'ledgerSummaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The balance, money in, and money out (LEDGER-1).

  LedgerSummaryProvider call(GroupId groupId) =>
      LedgerSummaryProvider._(argument: groupId, from: this);

  @override
  String toString() => r'ledgerSummaryProvider';
}

/// One line, live (LEDGER-3); null once it can't be read.

@ProviderFor(ledgerEntry)
final ledgerEntryProvider = LedgerEntryFamily._();

/// One line, live (LEDGER-3); null once it can't be read.

final class LedgerEntryProvider
    extends
        $FunctionalProvider<
          AsyncValue<LedgerEntry?>,
          LedgerEntry?,
          Stream<LedgerEntry?>
        >
    with $FutureModifier<LedgerEntry?>, $StreamProvider<LedgerEntry?> {
  /// One line, live (LEDGER-3); null once it can't be read.
  LedgerEntryProvider._({
    required LedgerEntryFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'ledgerEntryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ledgerEntryHash();

  @override
  String toString() {
    return r'ledgerEntryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<LedgerEntry?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<LedgerEntry?> create(Ref ref) {
    final argument = this.argument as String;
    return ledgerEntry(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerEntryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ledgerEntryHash() => r'abb759c49228992e5c558cf8861165bcdb65eec5';

/// One line, live (LEDGER-3); null once it can't be read.

final class LedgerEntryFamily extends $Family
    with $FunctionalFamilyOverride<Stream<LedgerEntry?>, String> {
  LedgerEntryFamily._()
    : super(
        retry: null,
        name: r'ledgerEntryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One line, live (LEDGER-3); null once it can't be read.

  LedgerEntryProvider call(String id) =>
      LedgerEntryProvider._(argument: id, from: this);

  @override
  String toString() => r'ledgerEntryProvider';
}

/// The payments on share [chargeId] that are in the ledger (LEDGER-5).

@ProviderFor(duesLinePayments)
final duesLinePaymentsProvider = DuesLinePaymentsFamily._();

/// The payments on share [chargeId] that are in the ledger (LEDGER-5).

final class DuesLinePaymentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Set<String>>,
          Set<String>,
          Stream<Set<String>>
        >
    with $FutureModifier<Set<String>>, $StreamProvider<Set<String>> {
  /// The payments on share [chargeId] that are in the ledger (LEDGER-5).
  DuesLinePaymentsProvider._({
    required DuesLinePaymentsFamily super.from,
    required (GroupId, String) super.argument,
  }) : super(
         retry: null,
         name: r'duesLinePaymentsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$duesLinePaymentsHash();

  @override
  String toString() {
    return r'duesLinePaymentsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<Set<String>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Set<String>> create(Ref ref) {
    final argument = this.argument as (GroupId, String);
    return duesLinePayments(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is DuesLinePaymentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$duesLinePaymentsHash() => r'1b95a8f6ad1f1c1db4136eb91f7444bf374b9944';

/// The payments on share [chargeId] that are in the ledger (LEDGER-5).

final class DuesLinePaymentsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Set<String>>, (GroupId, String)> {
  DuesLinePaymentsFamily._()
    : super(
        retry: null,
        name: r'duesLinePaymentsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The payments on share [chargeId] that are in the ledger (LEDGER-5).

  DuesLinePaymentsProvider call(GroupId groupId, String chargeId) =>
      DuesLinePaymentsProvider._(argument: (groupId, chargeId), from: this);

  @override
  String toString() => r'duesLinePaymentsProvider';
}

/// A receipt's bytes, for the viewer and Share (LEDGER-4).

@ProviderFor(ledgerReceiptBytes)
final ledgerReceiptBytesProvider = LedgerReceiptBytesFamily._();

/// A receipt's bytes, for the viewer and Share (LEDGER-4).

final class LedgerReceiptBytesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List?>,
          Uint8List?,
          FutureOr<Uint8List?>
        >
    with $FutureModifier<Uint8List?>, $FutureProvider<Uint8List?> {
  /// A receipt's bytes, for the viewer and Share (LEDGER-4).
  LedgerReceiptBytesProvider._({
    required LedgerReceiptBytesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'ledgerReceiptBytesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ledgerReceiptBytesHash();

  @override
  String toString() {
    return r'ledgerReceiptBytesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Uint8List?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List?> create(Ref ref) {
    final argument = this.argument as String;
    return ledgerReceiptBytes(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerReceiptBytesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ledgerReceiptBytesHash() =>
    r'1d50aea27dd03f8128ebbeb8ab6e94b5265fb8f7';

/// A receipt's bytes, for the viewer and Share (LEDGER-4).

final class LedgerReceiptBytesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Uint8List?>, String> {
  LedgerReceiptBytesFamily._()
    : super(
        retry: null,
        name: r'ledgerReceiptBytesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A receipt's bytes, for the viewer and Share (LEDGER-4).

  LedgerReceiptBytesProvider call(String path) =>
      LedgerReceiptBytesProvider._(argument: path, from: this);

  @override
  String toString() => r'ledgerReceiptBytesProvider';
}

/// A team's lines, newest first: the newest 100 live, then pages of 100
/// (queries are capped at 100, ARCH §10.2), each line from a page followed
/// on its own so an edit or a removal shows at once.

@ProviderFor(LedgerLines)
final ledgerLinesProvider = LedgerLinesFamily._();

/// A team's lines, newest first: the newest 100 live, then pages of 100
/// (queries are capped at 100, ARCH §10.2), each line from a page followed
/// on its own so an edit or a removal shows at once.
final class LedgerLinesProvider
    extends $NotifierProvider<LedgerLines, LedgerLinesState> {
  /// A team's lines, newest first: the newest 100 live, then pages of 100
  /// (queries are capped at 100, ARCH §10.2), each line from a page followed
  /// on its own so an edit or a removal shows at once.
  LedgerLinesProvider._({
    required LedgerLinesFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'ledgerLinesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ledgerLinesHash();

  @override
  String toString() {
    return r'ledgerLinesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  LedgerLines create() => LedgerLines();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerLinesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerLinesState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerLinesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ledgerLinesHash() => r'e14d1583242fda3c79f2fdec4ecc9b2c5a391b01';

/// A team's lines, newest first: the newest 100 live, then pages of 100
/// (queries are capped at 100, ARCH §10.2), each line from a page followed
/// on its own so an edit or a removal shows at once.

final class LedgerLinesFamily extends $Family
    with
        $ClassFamilyOverride<
          LedgerLines,
          LedgerLinesState,
          LedgerLinesState,
          LedgerLinesState,
          GroupId
        > {
  LedgerLinesFamily._()
    : super(
        retry: null,
        name: r'ledgerLinesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A team's lines, newest first: the newest 100 live, then pages of 100
  /// (queries are capped at 100, ARCH §10.2), each line from a page followed
  /// on its own so an edit or a removal shows at once.

  LedgerLinesProvider call(GroupId groupId) =>
      LedgerLinesProvider._(argument: groupId, from: this);

  @override
  String toString() => r'ledgerLinesProvider';
}

/// A team's lines, newest first: the newest 100 live, then pages of 100
/// (queries are capped at 100, ARCH §10.2), each line from a page followed
/// on its own so an edit or a removal shows at once.

abstract class _$LedgerLines extends $Notifier<LedgerLinesState> {
  late final _$args = ref.$arg as GroupId;
  GroupId get groupId => _$args;

  LedgerLinesState build(GroupId groupId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LedgerLinesState, LedgerLinesState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LedgerLinesState, LedgerLinesState>,
              LedgerLinesState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// The Ledger's filter chips and Show removed (LEDGER-1), kept while the
/// app runs, one per team.

@ProviderFor(LedgerFilterOptions)
final ledgerFilterOptionsProvider = LedgerFilterOptionsFamily._();

/// The Ledger's filter chips and Show removed (LEDGER-1), kept while the
/// app runs, one per team.
final class LedgerFilterOptionsProvider
    extends $NotifierProvider<LedgerFilterOptions, LedgerFilter> {
  /// The Ledger's filter chips and Show removed (LEDGER-1), kept while the
  /// app runs, one per team.
  LedgerFilterOptionsProvider._({
    required LedgerFilterOptionsFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'ledgerFilterOptionsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ledgerFilterOptionsHash();

  @override
  String toString() {
    return r'ledgerFilterOptionsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  LedgerFilterOptions create() => LedgerFilterOptions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LedgerFilter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LedgerFilter>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerFilterOptionsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ledgerFilterOptionsHash() =>
    r'bd3134ac248d638743e1af413d54576dd3f02077';

/// The Ledger's filter chips and Show removed (LEDGER-1), kept while the
/// app runs, one per team.

final class LedgerFilterOptionsFamily extends $Family
    with
        $ClassFamilyOverride<
          LedgerFilterOptions,
          LedgerFilter,
          LedgerFilter,
          LedgerFilter,
          GroupId
        > {
  LedgerFilterOptionsFamily._()
    : super(
        retry: null,
        name: r'ledgerFilterOptionsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Ledger's filter chips and Show removed (LEDGER-1), kept while the
  /// app runs, one per team.

  LedgerFilterOptionsProvider call(GroupId groupId) =>
      LedgerFilterOptionsProvider._(argument: groupId, from: this);

  @override
  String toString() => r'ledgerFilterOptionsProvider';
}

/// The Ledger's filter chips and Show removed (LEDGER-1), kept while the
/// app runs, one per team.

abstract class _$LedgerFilterOptions extends $Notifier<LedgerFilter> {
  late final _$args = ref.$arg as GroupId;
  GroupId get groupId => _$args;

  LedgerFilter build(GroupId groupId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LedgerFilter, LedgerFilter>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LedgerFilter, LedgerFilter>,
              LedgerFilter,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
