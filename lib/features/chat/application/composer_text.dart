import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'composer_text.g.dart';

/// Text for a message box, and what it's about (an event's ID): put there
/// again about the same thing, it takes the place of the one before.
typedef TextToSend = ({String about, String text});

/// Text another screen puts in a team's message box for the person to
/// check, change and send themselves (Share lineup, SCHED-17): [put] leaves
/// it here, and the box takes it as soon as the chat shows. Null while
/// there's none. It belongs to whoever put it there: signing out drops it,
/// as an unsent message never goes out under someone else's name (#214).
@Riverpod(keepAlive: true)
class ComposerText extends _$ComposerText {
  @override
  TextToSend? build(GroupId groupId) {
    ref.watch(authUserProvider.select((u) => u.value?.uid));
    return null;
  }

  /// Leaves [text] for the message box.
  void put(String text, {required String about}) =>
      state = (about: about, text: text);

  /// The box has it.
  void taken() => state = null;
}
