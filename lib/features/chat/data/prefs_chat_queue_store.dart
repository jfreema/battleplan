import 'dart:convert';

import 'package:battleplan/core/ids.dart';
import 'package:battleplan/features/chat/domain/chat_queue_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The send queue in SharedPreferences (localStorage on web), one JSON map
/// of team ID to its queued messages (CHAT-4), everyone's who uses this
/// device, each with its writer (#214).
class PrefsChatQueueStore implements ChatQueueStore {
  new(this._prefs);

  final SharedPreferencesWithCache _prefs;

  /// The one key it uses, for the cache's allow list in bootstrap.
  static const key = 'chatSendQueue';

  Map<String, dynamic> _all() {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on Object {
      return {};
    }
  }

  /// Everyone's messages waiting for a team, oldest first.
  List<SavedText> _saved(GroupId groupId) {
    final list = _all()[groupId.value];
    if (list is! List) return const [];
    return [
      for (final e in list)
        if (e is Map && e['id'] is String && e['text'] is String)
          SavedText(
            id: e['id'] as String,
            text: e['text'] as String,
            // Missing from what an app before 1.5.19 saved.
            authorId: switch (e['authorId']) {
              final String uid => uid,
              _ => null,
            },
            replyToId: e['replyToId'] as String?,
            mentions: [
              for (final uid in (e['mentions'] as List?) ?? const [])
                if (uid is String) uid,
            ],
            mentionNames: {
              for (final n in ((e['mentionNames'] as Map?) ?? const {}).entries)
                if (n.key is String && n.value is String)
                  n.key as String: n.value as String,
            },
            mentionsEveryone: e['mentionsEveryone'] == true,
            announcement: e['announcement'] == true,
          ),
    ];
  }

  @override
  List<SavedText> load(GroupId groupId, UserId? uid) => [
    for (final i in _saved(groupId))
      if (i.isFor(uid)) i,
  ];

  @override
  Future<void> save(GroupId groupId, UserId? uid, List<SavedText> items) {
    final all = _all();
    final queue = [
      for (final i in _saved(groupId))
        if (!i.isFor(uid)) i,
      ...items,
    ];
    if (queue.isEmpty) {
      all.remove(groupId.value);
    } else {
      all[groupId.value] = [
        for (final i in queue)
          {
            'id': i.id,
            'text': i.text,
            if (i.authorId != null) 'authorId': i.authorId,
            'replyToId': i.replyToId,
            if (i.mentions.isNotEmpty) 'mentions': i.mentions,
            if (i.mentionNames.isNotEmpty) 'mentionNames': i.mentionNames,
            if (i.mentionsEveryone) 'mentionsEveryone': true,
            if (i.announcement) 'announcement': true,
          },
      ];
    }
    return all.isEmpty
        ? _prefs.remove(key)
        : _prefs.setString(key, jsonEncode(all));
  }
}
