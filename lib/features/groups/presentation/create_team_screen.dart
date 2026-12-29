import 'dart:async';
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/services/time_zone_names.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/admin/admin.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/auth/auth.dart';
import 'package:battleplan/features/auth/domain/auth_user.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/features/groups/presentation/invite_screen.dart';
import 'package:battleplan/features/schedule/application/providers.dart'
    show viewerTimeZoneProvider;
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// TEAM-1 at `/g/new`: a team's name, sport, an optional logo, an optional
/// color, time zone, and an optional description; or, at
/// `/g/new?kind=group` (TEAM-14), a basic group's name and color only, kept
/// as simple as it can be: the time zone is the device's, and the rest can
/// be added in Admin settings. The creator becomes the owner and goes on to
/// "Invite your team". A team has players, guardians, and Plays (§6.3); a
/// group is everyone answering for themselves.
class CreateTeamScreen extends ConsumerStatefulWidget {
  const new({this.kind = GroupKind.team, super.key});

  /// A team, from Create a Team, or a group, from Create a Group.
  final GroupKind kind;

  @override
  ConsumerState<CreateTeamScreen> createState() => _CreateTeamScreenState();
}

class _CreateTeamScreenState extends ConsumerState<CreateTeamScreen> {
  /// How long Create waits for the server before saying it couldn't. A
  /// request can sit on a phone for minutes before it's sent, and would
  /// otherwise leave Create spinning.
  static const _saveTimeout = Duration(seconds: 30);

  /// How often the app asks whether the email is verified while this
  /// screen waits for it (#33): a link opened on a computer never brings
  /// the app back to the front.
  static const _recheckEvery = Duration(seconds: 10);

  /// This screen's attempt, the same on every retry, so a first request
  /// that arrives late and a retry make one team between them (TEAM-1).
  final String _requestId = newRequestId();

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  GroupKind get _kind => widget.kind;
  // None until one is picked (#21): it used to start on Baseball, and a
  // coach who missed the box got a baseball diamond in Plays.
  Sport? _sport;
  // Optional (TEAM-1): null is no color.
  int? _color = teamColorValues.first;
  Uint8List? _logo;
  String? _timeZone;
  List<String> _zones = const [];
  bool _saving = false;
  String? _error;

  /// Create was tapped before the email was verified (#33): the notice says
  /// it isn't yet, and once it is, the team is made with what was filled
  /// in then ([_tappedWith]) if nothing changed meanwhile.
  bool _waitingToVerify = false;
  Object? _tappedWith;
  Timer? _recheck;

  @override
  void initState() {
    super.initState();
    unawaited(_loadZones());
    ref.listenManual(authUserProvider, _onUser, fireImmediately: true);
  }

  /// What the form holds, to tell whether it changed while Create waited.
  Object _filledIn() => (
    _name.text.trim(),
    _description.text.trim(),
    _sport,
    _timeZone,
    _color,
    _logo,
  );

  /// Not verified: checks every [_recheckEvery] until it is (#33). Then a
  /// Create that waited on it goes ahead by itself, the same request, so
  /// it can't make two teams.
  void _onUser(AsyncValue<AuthUser?>? previous, AsyncValue<AuthUser?> next) {
    if (needsVerifiedEmail(next.value)) {
      _recheck ??= Timer.periodic(
        _recheckEvery,
        (_) => unawaited(recheckEmailVerified(ref)),
      );
      return;
    }
    _recheck?.cancel();
    _recheck = null;
    if (!_waitingToVerify || !needsVerifiedEmail(previous?.value)) return;
    final unchanged = _tappedWith == _filledIn();
    setState(() {
      _waitingToVerify = false;
      _tappedWith = null;
    });
    if (!unchanged) return;
    // After the banner's "Email verified…" is up: it goes, since the team
    // is being made and Invite says "Hornets is ready!".
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      unawaited(_create());
    });
  }

  /// Create waits for the email to be verified, with what's filled in now.
  void _waitForVerify() {
    if (!mounted) return;
    setState(() {
      _waitingToVerify = true;
      _tappedWith = _filledIn();
    });
  }

  /// A new team starts in the creator's zone (SET-7): the one they
  /// picked, which stays put while they travel, or this device's.
  Future<void> _loadZones() async {
    final mine = await ref.read(viewerTimeZoneProvider.future);
    final zones = await ref.read(timeZonesProvider).available();
    if (!mounted) return;
    setState(() {
      _timeZone = mine;
      _zones = TimeZoneNames.ordered(zones, keep: [mine]);
    });
  }

  @override
  void dispose() {
    _recheck?.cancel();
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final bytes = await ref.read(photoPickerProvider).pickProfilePhoto();
    if (bytes == null || !mounted) return;
    if (!mayUpload(context, ref, bytes.length)) return;
    setState(() => _logo = bytes);
  }

  static String _hex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Future<void> _create() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
      _waitingToVerify = false;
    });
    try {
      // Not verified as far as the app knows: it asks first, since the
      // link may have been opened just now. Still not: the notice says so,
      // and Create waits for it, with no error under the button (#33).
      if (needsVerifiedEmail(ref.read(authUserProvider).value) &&
          !await recheckEmailVerified(ref)) {
        _waitForVerify();
        return;
      }
      final id = await ref
          .read(groupRepositoryProvider)
          .createGroup(
            name: _name.text.trim(),
            kind: _kind,
            // The form has checked a team's was picked.
            sport: _kind == GroupKind.group ? Sport.other : _sport!,
            timeZone: _timeZone ?? 'America/Chicago',
            color: _color == null ? null : _hex(_color!),
            description: _description.text.trim(),
            requestId: _requestId,
          )
          .timeout(_saveTimeout);
      final logo = _logo;
      if (logo != null) {
        try {
          await ref
              .read(groupRepositoryProvider)
              .uploadLogo(id, logo)
              .timeout(_saveTimeout);
        } on Object catch (e) {
          if (e is! AppFailure && e is! TimeoutException) rethrow;
          // The team is made; the logo can be added in Team settings.
          if (mounted) showAppSnackBar(context, l10n.createTeamLogoFailed);
        }
      }
      // TEAM-1: the next screen is Invite, saying "Hornets is ready!"
      // (INV-1, #16).
      if (mounted) {
        context.go('/g/${id.value}/invite', extra: const InviteAfterCreate());
      }
    } on TimeoutException catch (error, stack) {
      // Said, and reported, like first-run setup's: it keeps someone from
      // making a team. Trying again is safe (_requestId).
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'create team',
          context: ErrorDescription('while creating the team'),
        ),
      );
      if (mounted) setState(() => _error = l10n.errorCreateTeam);
    } on EmailNotVerified {
      // The server still saw it unverified: the same wait as above.
      _waitForVerify();
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(
        () => _error = switch (e) {
          RateLimited() => l10n.createTeamRateLimited,
          TooManyTeams() => l10n.tooManyTeams,
          PermissionDenied() => l10n.createTeamTurnedOff,
          Offline() => l10n.signInOffline,
          _ => l10n.errorCreateTeam,
        },
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final error = _error;
    final c = GumdropColors.of(context);
    final unverified = needsVerifiedEmail(ref.watch(authUserProvider).value);
    return GumdropScaffold(
      maxWidth: 520,
      title: _kind == GroupKind.group ? l10n.createGroupTitle : l10n.createTeam,
      // Back to Teams, or the team whose switcher opened it (#14).
      backLabel: openerLabel(context),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                14,
                Space.page,
                Space.xl,
              ).aboveSystemBar(context),
              children: [
                // What's needed before anything is typed (#33).
                if (unverified) ...[
                  VerifyEmailNotice(
                    group: _kind == GroupKind.group,
                    waiting: _waitingToVerify,
                  ),
                  const SizedBox(height: 14),
                ],
                SettingsPanel(
                  radius: Corners.panel,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                  child: Builder(
                    builder: (context) {
                      final card = GumdropColors.of(context);
                      final field = gumdropFieldText(context);
                      final group = _kind == GroupKind.group;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // What a group is for (TEAM-14).
                          if (group) ...[
                            Text(
                              l10n.kindGroupHelp,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: card.textMuted),
                            ),
                            const SizedBox(height: 9),
                          ],
                          LabeledField(
                            label: group
                                ? l10n.groupNameLabel
                                : l10n.teamNameLabel,
                            child: TextFormField(
                              controller: _name,
                              maxLength: Limits.groupNameMax,
                              textCapitalization: TextCapitalization.words,
                              style: field,
                              decoration: gumdropField(),
                              validator: (v) => (v ?? '').trim().isEmpty
                                  ? l10n.teamNameRequired
                                  : null,
                            ),
                          ),
                          if (!group) ...[
                            const SizedBox(height: 9),
                            LabeledField(
                              label: l10n.sportLabel,
                              child: DropdownButtonFormField<Sport>(
                                initialValue: _sport,
                                isExpanded: true,
                                style: field?.copyWith(color: card.textPrimary),
                                decoration: gumdropField(),
                                // "Choose a sport" until one is (#21).
                                hint: Text(
                                  l10n.sportChoose,
                                  overflow: TextOverflow.ellipsis,
                                  style: field?.copyWith(color: card.textMuted),
                                ),
                                validator: (s) =>
                                    s == null ? l10n.sportRequired : null,
                                // Picking one takes "Choose your team's
                                // sport." away at once.
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                icon: Icon(
                                  AppIcons.expand,
                                  size: 24,
                                  color: card.textMuted,
                                ),
                                borderRadius: BorderRadius.circular(
                                  Corners.input,
                                ),
                                items: [
                                  for (final s in Sport.values)
                                    DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        sportName(l10n, s),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (s) => setState(() => _sport = s),
                              ),
                            ),
                          ],
                          // A group takes the device's time zone (TEAM-14).
                          if (!group) ...[
                            const SizedBox(height: 9),
                            LabeledField(
                              label: l10n.timeZoneLabel,
                              child: DropdownButtonFormField<String>(
                                initialValue: _timeZone,
                                isExpanded: true,
                                style: field?.copyWith(color: card.textPrimary),
                                decoration: gumdropField(),
                                icon: Icon(
                                  AppIcons.expand,
                                  size: 24,
                                  color: card.textMuted,
                                ),
                                borderRadius: BorderRadius.circular(
                                  Corners.input,
                                ),
                                items: [
                                  for (final z in _zones)
                                    DropdownMenuItem(
                                      value: z,
                                      child: Text(
                                        TimeZoneNames.label(z),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (z) => setState(() => _timeZone = z),
                              ),
                            ),
                            const SizedBox(height: 9),
                            LabeledField(
                              label: l10n.teamDescriptionLabel,
                              child: TextFormField(
                                controller: _description,
                                maxLength: 500,
                                maxLines: 3,
                                minLines: 1,
                                style: field,
                                decoration: gumdropField(),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                // A group's logo can be added later (TEAM-14).
                if (_kind == GroupKind.team) ...[
                  const SizedBox(height: 12),
                  PageHeading(l10n.teamLogoLabel),
                  const SizedBox(height: 10),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: Space.sm,
                    runSpacing: Space.sm,
                    children: [
                      if (_logo != null) ...[
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(color: c.divider, spreadRadius: 2),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Image.memory(
                              _logo!,
                              width: 58,
                              height: 58,
                              fit: BoxFit.cover,
                              semanticLabel: l10n.teamLogoLabel,
                            ),
                          ),
                        ),
                      ],
                      OutlinedButton.icon(
                        onPressed: () => unawaited(_pickLogo()),
                        icon: const Icon(AppIcons.photo),
                        label: Text(
                          _logo == null ? l10n.addLogo : l10n.changeLogo,
                        ),
                      ),
                      if (_logo != null)
                        TextButton(
                          onPressed: () => setState(() => _logo = null),
                          child: Text(l10n.removeLogo),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                PageHeading(
                  _kind == GroupKind.group
                      ? l10n.groupColorLabel
                      : l10n.teamColorLabel,
                ),
                const SizedBox(height: 10),
                // Optional (TEAM-1): "No color" first.
                TeamColorGrid(
                  selected: _color,
                  allowNone: true,
                  onPick: (argb) => setState(() => _color = argb),
                ),
                const SizedBox(height: 6),
                Text(
                  _kind == GroupKind.group
                      ? l10n.groupColorTintNote
                      : l10n.teamColorTintNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: c.textMutedOnPage,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: Space.md),
                  Text(
                    error,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: Space.xl),
                FilledButton(
                  onPressed: _saving || _timeZone == null
                      ? null
                      : () => unawaited(_create()),
                  child: Text(
                    _kind == GroupKind.group
                        ? l10n.createGroupTitle
                        : l10n.createTeam,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The display name of a sport.
String sportName(AppLocalizations l10n, Sport sport) => switch (sport) {
  Sport.baseball => l10n.sportBaseball,
  Sport.basketball => l10n.sportBasketball,
  Sport.football => l10n.sportFootball,
  Sport.hockey => l10n.sportHockey,
  Sport.lacrosse => l10n.sportLacrosse,
  Sport.soccer => l10n.sportSoccer,
  Sport.softball => l10n.sportSoftball,
  Sport.volleyball => l10n.sportVolleyball,
  Sport.other => l10n.sportOther,
};
