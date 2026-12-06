import 'dart:async';

import 'package:battleplan/features/chat/domain/emoji.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'emoji.g.dart';

/// Where the emoji panel's list comes from (#170). Overridden in
/// app/providers.dart.
@Riverpod(keepAlive: true)
EmojiRepository emojiRepository(Ref ref) =>
    throw UnimplementedError('Wired in app/providers.dart');

/// Every emoji the panel offers (#170), made once: the first time the
/// panel opens, or a ":word" is typed.
@Riverpod(keepAlive: true)
Future<EmojiCatalog> emojiCatalog(Ref ref) =>
    ref.watch(emojiRepositoryProvider).load();

/// The emoji last picked on this device, the latest first (#170).
@Riverpod(keepAlive: true)
class RecentEmojis extends _$RecentEmojis {
  @override
  List<String> build() => ref.watch(localPrefsRepositoryProvider).recentEmojis;

  /// [char] was just picked: it goes first, and the device keeps the list.
  void used(String char) {
    state = withRecentEmoji(state, char);
    unawaited(ref.read(localPrefsRepositoryProvider).setRecentEmojis(state));
  }
}
