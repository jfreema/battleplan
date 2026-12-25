// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'composer_text.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Text another screen puts in a team's message box for the person to
/// check, change and send themselves (Share lineup, SCHED-17): [put] leaves
/// it here, and the box takes it as soon as the chat shows. Null while
/// there's none. It belongs to whoever put it there: signing out drops it,
/// as an unsent message never goes out under someone else's name (#214).

@ProviderFor(ComposerText)
final composerTextProvider = ComposerTextFamily._();

/// Text another screen puts in a team's message box for the person to
/// check, change and send themselves (Share lineup, SCHED-17): [put] leaves
/// it here, and the box takes it as soon as the chat shows. Null while
/// there's none. It belongs to whoever put it there: signing out drops it,
/// as an unsent message never goes out under someone else's name (#214).
final class ComposerTextProvider
    extends $NotifierProvider<ComposerText, TextToSend?> {
  /// Text another screen puts in a team's message box for the person to
  /// check, change and send themselves (Share lineup, SCHED-17): [put] leaves
  /// it here, and the box takes it as soon as the chat shows. Null while
  /// there's none. It belongs to whoever put it there: signing out drops it,
  /// as an unsent message never goes out under someone else's name (#214).
  ComposerTextProvider._({
    required ComposerTextFamily super.from,
    required GroupId super.argument,
  }) : super(
         retry: null,
         name: r'composerTextProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$composerTextHash();

  @override
  String toString() {
    return r'composerTextProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  ComposerText create() => ComposerText();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TextToSend? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TextToSend?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ComposerTextProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$composerTextHash() => r'74fa3adc52743c8cc4af37d14a1ce789f4101079';

/// Text another screen puts in a team's message box for the person to
/// check, change and send themselves (Share lineup, SCHED-17): [put] leaves
/// it here, and the box takes it as soon as the chat shows. Null while
/// there's none. It belongs to whoever put it there: signing out drops it,
/// as an unsent message never goes out under someone else's name (#214).

final class ComposerTextFamily extends $Family
    with
        $ClassFamilyOverride<
          ComposerText,
          TextToSend?,
          TextToSend?,
          TextToSend?,
          GroupId
        > {
  ComposerTextFamily._()
    : super(
        retry: null,
        name: r'composerTextProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Text another screen puts in a team's message box for the person to
  /// check, change and send themselves (Share lineup, SCHED-17): [put] leaves
  /// it here, and the box takes it as soon as the chat shows. Null while
  /// there's none. It belongs to whoever put it there: signing out drops it,
  /// as an unsent message never goes out under someone else's name (#214).

  ComposerTextProvider call(GroupId groupId) =>
      ComposerTextProvider._(argument: groupId, from: this);

  @override
  String toString() => r'composerTextProvider';
}

/// Text another screen puts in a team's message box for the person to
/// check, change and send themselves (Share lineup, SCHED-17): [put] leaves
/// it here, and the box takes it as soon as the chat shows. Null while
/// there's none. It belongs to whoever put it there: signing out drops it,
/// as an unsent message never goes out under someone else's name (#214).

abstract class _$ComposerText extends $Notifier<TextToSend?> {
  late final _$args = ref.$arg as GroupId;
  GroupId get groupId => _$args;

  TextToSend? build(GroupId groupId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TextToSend?, TextToSend?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TextToSend?, TextToSend?>,
              TextToSend?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
