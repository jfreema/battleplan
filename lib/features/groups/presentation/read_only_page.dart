import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What a read-only member (TEAM-18) gets in place of a page that's only
/// for doing something, such as Add a player or a new event. Nothing in
/// the app leads them to one: they came by its address, or were made
/// read-only with it open.
class ReadOnlyPage extends StatelessWidget {
  const new({super.key});

  /// Whether the signed-in person gets it on [groupId]. Not a super admin,
  /// who can do all of it on any team (SPEC §3).
  static bool showsOn(WidgetRef ref, GroupId groupId) =>
      ref.watch(readOnlyHereProvider(groupId)) &&
      !ref.watch(
        authUserProvider.select((a) => a.value?.isSuperAdmin ?? false),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const CampAppBar(),
    body: EmptyState(
      icon: AppIcons.readOnly,
      message: AppLocalizations.of(context).readOnlyNotice,
    ),
  );
}
