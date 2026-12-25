import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/plays_icon.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/plays/application/providers.dart';
import 'package:battleplan/features/plays/domain/play_rules.dart';
import 'package:battleplan/features/plays/presentation/play_editor_screen.dart';
import 'package:battleplan/features/plays/presentation/play_screen.dart';
import 'package:battleplan/features/plays/presentation/plays_screen.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// `/g/:groupId/plays` (SPEC §6.16): the whiteboard for the team's coaches,
/// with what was last drawn on this device, or the team's sport's board;
/// the saved plays for everyone else.
class PlaysRoute extends ConsumerWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(settledGroupProvider(groupId)).value;
    final me = ref.watch(myMembershipProvider(groupId));
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    if (group == null) {
      // The saved plays' shape until the team loads, not a spinner (#25).
      return const Scaffold(
        body: SkeletonGrid(
          aspect: 0.9,
          padding: EdgeInsets.fromLTRB(16, 14, 16, Space.xl),
        ),
      );
    }
    if (!canEditPlays(group, me, superAdmin: superAdmin)) {
      return SavedPlaysScreen(groupId: groupId, tabRoot: true);
    }
    // A play put on the whiteboard makes a new editor, with it.
    final revision = ref.watch(whiteboardRevisionProvider);
    final kept = ref.read(whiteboardStoreProvider).load(groupId);
    return PlayEditorScreen(
      key: ValueKey(revision),
      groupId: groupId,
      whiteboard: true,
      freshBoard: kept == null,
      initial: kept ?? draftFor(defaultChoice(group.sport)),
    );
  }
}

/// `/g/:groupId/plays/:playId/edit`: the editor on a saved play. A
/// read-only member (TEAM-18) who opens the address sees the play instead.
class EditPlayRoute extends ConsumerWidget {
  const new({required this.groupId, required this.playId, super.key});

  final GroupId groupId;
  final PlayId playId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ReadOnlyPage.showsOn(ref, groupId)) {
      return PlayScreen(groupId: groupId, playId: playId);
    }
    final async = ref.watch(playProvider(playId));
    final play = async.value;
    if (play == null) {
      return Scaffold(
        appBar: const CampAppBar(),
        body: async.isLoading
            ? const Center(child: CircularProgressIndicator())
            : EmptyState(
                art: const PlaysIcon(colorful: true, size: 64),
                message: AppLocalizations.of(context).playGone,
              ),
      );
    }
    return PlayEditorScreen(
      // A new editor if the play is swapped out from under it.
      key: ValueKey(play.id),
      groupId: groupId,
      playId: play.id,
      initial: (
        board: play.board,
        variant: play.variant,
        title: play.title,
        note: play.note,
        steps: play.steps,
      ),
    );
  }
}
