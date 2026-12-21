import 'dart:async';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/presentation/color_scheme_screen.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Admin settings → Special edition theme (#208, the owner 2026-12-21: "once
/// in premium mode, the special edition themes like the ugly sweater theme
/// should be handled and applied in the team's admin settings."): the team's
/// admins turn a special edition color scheme (#200) on for everyone, or
/// off, the same switch a super admin has in the Super Admin Panel. While
/// one is on, everyone on the team sees it over the team's default and their
/// own pick, and can pick another for themselves; turning it off puts all of
/// that back.
///
/// The first row is Off, drawn in the team's own scheme ([offLook]), then
/// one row for each special edition, with the one that's on checked. Only a
/// team whose plan has them ([offered]) is offered them; nothing here says
/// why or names a plan. One left on for a team that hasn't got them any
/// more can still be turned off: it's listed, checked, under Off.
class SpecialThemeSection extends StatelessWidget {
  const new({
    required this.group,
    required this.offLook,
    required this.offered,
    required this.onTurn,
    super.key,
  });

  final Group group;

  /// What the Off row is drawn in: the team's own default, else my own.
  final TeamScheme offLook;

  /// Whether the team may turn one on: its plan has special edition themes
  /// (`Group.hasSpecialSchemes`).
  final bool offered;

  /// Turns a scheme on, or with null the one that's on off; it asks first.
  final Future<void> Function(TeamScheme? scheme) onTurn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final text = Theme.of(context).textTheme;
    final on = group.specialScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          group.isGroup
              ? l10n.specialThemeIntroGroup(group.name)
              : l10n.specialThemeIntro(group.name),
          style: text.bodyMedium?.copyWith(color: c.textMutedOnPage),
        ),
        const SizedBox(height: 10),
        Container(height: 1, color: c.divider),
        SchemeRow(
          key: const ValueKey('special-theme-off'),
          scheme: offLook,
          title: l10n.specialThemeOff,
          subtitle: group.isGroup
              ? l10n.specialThemeOffSubtitleGroup
              : l10n.specialThemeOffSubtitle,
          selected: on == null,
          onTap: () {
            if (on != null) unawaited(onTurn(null));
          },
        ),
        Container(height: 1, color: c.divider),
        for (final scheme in specialEditionSchemes)
          if (offered || scheme == on) ...[
            SchemeRow(
              key: ValueKey('special-theme-${scheme.value}'),
              scheme: scheme,
              title: scheme.label(l10n),
              subtitle: scheme.shortLabel(l10n),
              selected: scheme == on,
              onTap: () {
                if (scheme != on && offered) unawaited(onTurn(scheme));
              },
            ),
            Container(height: 1, color: c.divider),
          ],
      ],
    );
  }
}
