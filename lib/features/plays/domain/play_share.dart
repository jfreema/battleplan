import 'dart:math';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/features/plays/domain/play.dart';

/// A play shared with another team (BOARD-6, #141): a copy of its drawing
/// under a code, which whoever has it opens for [Limits.playShareDays]
/// days to add a copy of their own to a team they coach. The copy is the play as it was when it was shared; nothing
/// links it to the play, or to the team, it came from.
typedef SharedPlay = ({
  String code,
  PlayDraft play,

  /// Who shared it, by the name their team knows them by.
  String sharedByName,

  /// When the code stops working; null until the server has stamped it.
  DateTime? expiresAt,
});

/// The letters and digits a code is made of: none that's mistaken for
/// another when read aloud or typed (no I or 1, no O or 0).
const shareCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// A new code: [Limits.playShareCodeLength] of [shareCodeAlphabet] at
/// random, about a million billion of them, so one can't be guessed.
String newShareCode([Random? random]) {
  final r = random ?? Random.secure();
  return String.fromCharCodes([
    for (var i = 0; i < Limits.playShareCodeLength; i++)
      shareCodeAlphabet.codeUnitAt(r.nextInt(shareCodeAlphabet.length)),
  ]);
}

/// [typed] as a code, whatever its capitals, spaces and dashes, or null if
/// it isn't one.
String? parseShareCode(String typed) {
  final code = typed.toUpperCase().replaceAll(RegExp(r'[\s\-–—]'), '');
  if (code.length != Limits.playShareCodeLength) return null;
  for (final unit in code.codeUnits) {
    if (!shareCodeAlphabet.codeUnits.contains(unit)) return null;
  }
  return code;
}

/// [code] as it's shown and read out: two halves, "7K3F9-QXM2B".
String showShareCode(String code) {
  final half = code.length ~/ 2;
  return '${code.substring(0, half)}-${code.substring(half)}';
}

/// [play]'s drawing as it leaves the team: no marker is tied to a roster
/// player, and one that was keeps its label only if it's a number. A
/// player's name never goes to another team.
PlayDraft shareablePlay(Play play) => (
  board: play.board,
  variant: play.variant,
  title: play.title,
  note: play.note,
  steps: [
    for (final step in play.steps)
      PlayStep(
        elements: [
          for (final e in step.elements)
            switch (e) {
              MarkerElement(playerId: final _?) => e.copyWith(
                playerId: null,
                label: RegExp(r'^\d+$').hasMatch(e.label) ? e.label : '',
              ),
              _ => e,
            },
        ],
      ),
  ],
);
