import 'dart:async';

import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/links.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/chat/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/settings/application/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'opening_team.g.dart';

/// The team whose chat the app is about to open on: the one it was left on
/// ([last], `LocalPrefsRepository.lastTeamRoute`), when the app starts at
/// '/' or at that same chat's address. Null when it opens anywhere else.
GroupId? openingTeam({required String start, required String? last}) {
  final chat = RegExp(r'^/g/([^/]+)/chat$');
  final team = chat.firstMatch(last ?? '')?.group(1);
  if (team == null) return null;
  final uri = Uri.tryParse(start) ?? Uri(path: '/');
  final path = (stripAppPrefix(uri) ?? uri).path;
  final here = path.isEmpty || path == '/' || path == '/g/$team/chat';
  return here ? GroupId(team) : null;
}

/// The address the app was started at: '/' on a phone, the page's on the
/// web.
@Riverpod(keepAlive: true)
String startRoute(Ref ref) =>
    WidgetsBinding.instance.platformDispatcher.defaultRouteName;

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
@Riverpod(keepAlive: true)
void warmOpeningTeam(Ref ref) {
  final uid = ref.watch(authUserProvider.select((a) => a.value?.uid));
  if (uid == null) return;
  final id = openingTeam(
    start: ref.read(startRouteProvider),
    last: ref.read(localPrefsRepositoryProvider).lastTeamRoute,
  );
  if (id == null) return;
  final team = ref.listen(groupProvider(id), (_, _) {});
  final messages = ref
      .read(messageRepositoryProvider)
      .watchNewest(id)
      // Refused when I'm not on the team, which the screens say.
      .listen((_) {}, onError: (Object _) {});
  void letGo() {
    team.close();
    unawaited(messages.cancel());
  }

  Timer? done;
  ref
    ..listen(myMembershipsProvider, fireImmediately: true, (_, mine) {
      if (done != null || mine.isLoading || !mine.hasValue) return;
      final member = mine.value!.any((m) => m.groupId == id);
      done = Timer(member ? const Duration(seconds: 10) : .zero, letGo);
    })
    ..onDispose(() {
      done?.cancel();
      letGo();
    });
}
