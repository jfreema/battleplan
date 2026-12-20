import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/candy.dart';
import 'package:battleplan/core/design/fonts.dart';
import 'package:battleplan/core/design/gumdrop_buttons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/gumdrop_style.dart';
import 'package:battleplan/core/design/schemes.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/haptics.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/adaptive_sheet.dart';
import 'package:battleplan/core/widgets/back_chevron.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/camp_lettering.dart';
import 'package:battleplan/core/widgets/candy_box.dart';
import 'package:battleplan/core/widgets/candy_sprinkles.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/dog_tag.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/focus_ring_ink.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/whole_words.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/group.dart';
import 'package:battleplan/features/groups/domain/membership.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/players/application/providers.dart';
import 'package:battleplan/features/players/domain/player.dart';
import 'package:battleplan/features/players/players.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/event_draft.dart';
import 'package:battleplan/features/schedule/domain/event_repository.dart';
import 'package:battleplan/features/schedule/domain/rsvp.dart';
import 'package:battleplan/features/schedule/domain/rsvp_repository.dart';
import 'package:battleplan/features/schedule/domain/schedule_rules.dart';
import 'package:battleplan/features/schedule/domain/website.dart';
import 'package:battleplan/features/schedule/presentation/event_actions.dart';
import 'package:battleplan/features/schedule/presentation/event_assignments.dart';
import 'package:battleplan/features/schedule/presentation/event_row.dart';
import 'package:battleplan/features/schedule/presentation/google_address.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/features/schedule/presentation/schedule_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// An event's page (SCHED-4): every field, big Going / Maybe / Not going
/// buttons (one set per player I'm linked to, and Me, PLAYER-6), who's
/// coming,
/// Add to calendar, Share, Directions, and for admins Edit, Duplicate,
/// Cancel, Delete, and Set RSVP for someone.
class EventDetailsScreen extends ConsumerWidget {
  const new({required this.groupId, required this.eventId, super.key});

  final GroupId groupId;
  final EventId eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(eventProvider(eventId));
    final event = async.value;
    final group = ref.watch(settledGroupProvider(groupId)).value;
    final zone = ref.watch(viewerTimeZoneProvider).value;
    if (event == null || group == null || zone == null) {
      return Scaffold(
        appBar: const CampAppBar(),
        body: async.isLoading || group == null || zone == null
            ? const SkeletonList()
            // An event that couldn't be read (#40), not one that's gone.
            : async.hasError
            ? LoadError(onRetry: () => ref.invalidate(eventProvider(eventId)))
            : EmptyState(icon: AppIcons.event, message: l10n.eventNotFound),
      );
    }
    final me = ref.watch(myMembershipProvider(groupId));
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    final canManage = canManageEvent(event, group, me, superAdmin: superAdmin);
    final canCreate = canCreateEvents(group, me, superAdmin: superAdmin);

    Future<void> onMenu(_Action a) async {
      switch (a) {
        case _Action.edit:
          var scope = '';
          if (event.inSeries) {
            final s = await askSeriesScope(context, l10n.seriesEditTitle);
            if (s == null || !context.mounted) return;
            scope = '?scope=${s.value}';
          }
          unawaited(
            context.push(
              '/g/${groupId.value}/schedule/e/${eventId.value}/edit$scope',
            ),
          );
        case _Action.duplicate:
          if (group.storageFull) {
            showSaveFailure(context, const StorageFull());
            return;
          }
          unawaited(
            context.push(
              '/g/${groupId.value}/schedule/new?from=${eventId.value}',
            ),
          );
        case _Action.cancel:
          await cancelEventFlow(context, ref, event);
        case _Action.delete:
          final deleted = await deleteEventFlow(context, ref, event);
          if (deleted && context.mounted) {
            showAppSnackBar(context, l10n.eventDeleted);
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/g/${groupId.value}/schedule');
            }
          }
        case _Action.repost:
          await _repostToChat(
            context,
            ref,
            event,
            group,
            me,
            superAdmin: superAdmin,
          );
        case _Action.emailRsvp:
          await _emailRsvpReminder(context, ref, event);
      }
    }

    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    IconButton action(String tip, IconData glyph, VoidCallback onTap) =>
        IconButton(
          tooltip: tip,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: EdgeInsets.zero,
          iconSize: 24,
          icon: Icon(glyph),
          onPressed: onTap,
        );
    return Scaffold(
      appBar: CampAppBar(
        // The back row only: the opener's name, or the chevron alone from
        // a notification or a link.
        toolbarHeight: 48,
        automaticallyImplyLeading: false,
        excludeHeaderSemantics: true,
        titleSpacing: 4,
        title: canPop
            ? Align(
                alignment: AlignmentDirectional.centerStart,
                child: BackChevron(
                  label: switch (backLabelFrom(context, '')) {
                    final from? when from.isNotEmpty => from,
                    _ => null,
                  },
                ),
              )
            : null,
        actionsPadding: const EdgeInsetsDirectional.only(end: 4),
        actions: [
          action(
            l10n.eventAddToCalendar,
            AppIcons.addToCalendar,
            () => unawaited(addToCalendar(context, ref, event)),
          ),
          action(
            l10n.share,
            AppIcons.share,
            () => unawaited(shareEvent(context, ref, event)),
          ),
          if (canManage || canCreate)
            PopupMenuButton<_Action>(
              iconSize: 24,
              icon: const Icon(AppIcons.menu),
              tooltip: l10n.eventMoreActions,
              onSelected: (a) => unawaited(onMenu(a)),
              itemBuilder: (_) => [
                if (canManage)
                  PopupMenuItem(
                    value: _Action.edit,
                    child: Text(l10n.eventEdit),
                  ),
                if (canCreate)
                  PopupMenuItem(
                    value: _Action.duplicate,
                    child: Text(l10n.eventDuplicate),
                  ),
                // A reminder by hand, in the chat (SCHED-8).
                if (canRepost(event, group, me, superAdmin: superAdmin))
                  PopupMenuItem(
                    value: _Action.repost,
                    child: Text(l10n.eventRepost),
                  ),
                // RSVPs by email for whoever hasn't answered (SCHED-14).
                if (canEmailRsvpReminder(
                  event,
                  group,
                  me,
                  superAdmin: superAdmin,
                ))
                  PopupMenuItem(
                    value: _Action.emailRsvp,
                    child: Text(l10n.eventEmailRsvp),
                  ),
                // The risky ones apart, under a line, in the warning red
                // (#35); both still ask first.
                if (canManage) const PopupMenuDivider(),
                if (canManage && !event.isCanceled)
                  PopupMenuItem(
                    value: _Action.cancel,
                    child: _Danger(l10n.eventCancel),
                  ),
                if (canManage)
                  PopupMenuItem(
                    value: _Action.delete,
                    child: _Danger(l10n.eventDelete),
                  ),
              ],
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: _Details(event: event, group: group, me: me, zone: zone),
        ),
      ),
    );
  }
}

enum _Action { edit, duplicate, repost, emailRsvp, cancel, delete }

/// Emails the people linked to players who haven't RSVP'd, after asking
/// how many it will be (SCHED-14). They answer from the email.
Future<void> _emailRsvpReminder(
  BuildContext context,
  WidgetRef ref,
  Event event,
) async {
  final l10n = AppLocalizations.of(context);
  final repo = ref.read(eventRepositoryProvider);
  void say(String text) {
    if (context.mounted) showAppSnackBar(context, text);
  }

  String failure(AppFailure e) => switch (e) {
    RateLimited(message: 'emailed-this-week') => l10n.eventEmailRsvpThisWeek,
    RateLimited() => l10n.eventEmailRsvpLimit,
    PermissionDenied() => l10n.notAllowed,
    _ => l10n.eventEmailRsvpFailed,
  };
  try {
    final count = await repo.emailRsvpReminder(event.id, dryRun: true);
    if (!context.mounted) return;
    if (count.people == 0) {
      return say(
        count.unreachable > 0
            ? l10n.eventEmailRsvpNobody
            : l10n.eventEmailRsvpEveryone,
      );
    }
    final ok = await showConfirmDialog(
      context,
      title: l10n.eventEmailRsvpTitle(count.people),
      message: [
        l10n.eventEmailRsvpBody,
        // Today's limits can leave some for another day (SCHED-14).
        if (count.skipped > 0) l10n.eventEmailRsvpRest(count.skipped),
      ].join(' '),
      confirmLabel: l10n.eventEmailRsvpConfirm,
      cancelLabel: l10n.cancel,
    );
    if (!ok || !context.mounted) return;
    final sent = await repo.emailRsvpReminder(event.id);
    final emailed = sent.people - sent.failed;
    say(
      emailed > 0
          ? [
              l10n.eventEmailRsvpSent(emailed),
              if (sent.skipped > 0) l10n.eventEmailRsvpRest(sent.skipped),
            ].join(' ')
          : sent.people == 0
          ? l10n.eventEmailRsvpEveryone
          : l10n.eventEmailRsvpFailed,
    );
  } on AppFailure catch (e) {
    say(failure(e));
  }
}

/// Posts [event] in the chat again as a reminder, after asking (SCHED-8).
/// While it still takes answers, the question is who gets a notification
/// (#161): only people who haven't RSVP'd, picked first, or everyone
/// except Can't go. After that, or on a team with no players to answer,
/// it's everyone except Can't go.
Future<void> _repostToChat(
  BuildContext context,
  WidgetRef ref,
  Event event,
  Group group,
  Membership? me, {
  required bool superAdmin,
}) async {
  final l10n = AppLocalizations.of(context);
  final tally = _unanswered(ref, event, group);
  final ReminderAudience? audience;
  if (canRemindUnanswered(event, group, me, superAdmin: superAdmin) &&
      (tally == null || tally.total > 0)) {
    audience = await _askReminderAudience(
      context,
      unanswered: tally?.open,
      coaches: tally?.coaches ?? 0,
      isTeam: group.hasPlayers,
    );
  } else {
    final ok = await showConfirmDialog(
      context,
      title: l10n.eventRepostTitle,
      message: l10n.eventRepostBody,
      confirmLabel: l10n.eventRepostConfirm,
      cancelLabel: l10n.cancel,
    );
    audience = ok ? ReminderAudience.everyone : null;
  }
  if (audience == null || !context.mounted) return;
  try {
    await ref
        .read(eventRepositoryProvider)
        .repostToChat(event.id, audience: audience);
    if (context.mounted) showAppSnackBar(context, l10n.eventReposted);
  } on AppFailure catch (e) {
    if (!context.mounted) return;
    showAppSnackBar(context, switch (e) {
      RateLimited() => l10n.eventRepostTooSoon,
      PermissionDenied() => l10n.notAllowed,
      // Answers closed while the question was up.
      InvalidInput(
        message: 'no-rsvps' || 'event-started' || 'deadline-passed',
      ) =>
        l10n.eventRsvpRefused,
      _ => l10n.eventRepostFailed,
    });
  }
}

/// Who can answer [event] and how many haven't ([unansweredOf]), once its
/// answers, roster, and players are in; null before. On a team whose
/// coaches RSVP too (#199), the coaches with no answer are counted apart.
({int open, int coaches, int total})? _unanswered(
  WidgetRef ref,
  Event event,
  Group group,
) {
  final isTeam = group.hasPlayers;
  final rsvps = ref.read(eventRsvpsProvider(group.id, event.id)).value;
  final roster = ref.read(rosterProvider(group.id)).value;
  final players = isTeam
      ? ref.read(playersProvider(group.id)).value
      : const <Player>[];
  if (rsvps == null || roster == null || players == null) return null;
  return unansweredOf(
    countedAnswersOn(group, rsvps),
    roster,
    players,
    isTeam: isTeam,
    links: group.asksCoaches
        ? ref.read(guardianLinksProvider(group.id)).value ?? const []
        : const [],
    coachesRsvp: group.asksCoaches,
  );
}

/// Who a reminder posted in the chat notifies (SCHED-8, #161): "Only
/// people who haven't RSVP'd", picked first, under it how many
/// [unanswered] there are (players on a team, [isTeam], people in a
/// group), or "Everyone except Can't go". On a team whose coaches RSVP
/// too (#199), the [coaches] with no answer are among them and are said
/// too: "3 players and 1 coach haven't answered". With everyone answered,
/// the first is off and the second picked. Null when canceled.
Future<ReminderAudience?> _askReminderAudience(
  BuildContext context, {
  required int? unanswered,
  required bool isTeam,
  int coaches = 0,
}) {
  final l10n = AppLocalizations.of(context);
  final allAnswered = unanswered == 0 && coaches == 0;
  var audience = allAnswered
      ? ReminderAudience.everyone
      : ReminderAudience.unanswered;
  return showCardDialog<ReminderAudience>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(l10n.eventRepostTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.eventRepostWho),
              const SizedBox(height: Space.sm),
              RadioGroup<ReminderAudience>(
                groupValue: audience,
                onChanged: (a) => setState(() => audience = a ?? audience),
                child: Column(
                  children: [
                    RadioListTile<ReminderAudience>(
                      contentPadding: EdgeInsets.zero,
                      value: ReminderAudience.unanswered,
                      enabled: !allAnswered,
                      title: Text(l10n.eventRepostUnanswered),
                      subtitle: switch (unanswered) {
                        null => null,
                        0 when coaches == 0 => Text(
                          l10n.eventRepostAllAnswered,
                        ),
                        0 => Text(l10n.eventRepostUnansweredCoaches(coaches)),
                        final n when coaches > 0 => Text(
                          l10n.eventRepostUnansweredBoth(n, coaches),
                        ),
                        final n when isTeam => Text(
                          l10n.eventRepostUnansweredPlayers(n),
                        ),
                        final n => Text(l10n.eventRepostUnansweredPeople(n)),
                      },
                    ),
                    RadioListTile<ReminderAudience>(
                      contentPadding: EdgeInsets.zero,
                      value: ReminderAudience.everyone,
                      title: Text(l10n.eventRepostEveryone),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(audience),
            child: Text(l10n.eventRepostConfirm),
          ),
        ],
      ),
    ),
  );
}

class _Details extends ConsumerWidget {
  const new({
    required this.event,
    required this.group,
    required this.me,
    required this.zone,
  });

  final Event event;
  final Group group;
  final Membership? me;
  final String zone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final series = event.seriesId == null
        ? null
        : ref.watch(eventSeriesProvider(event.seriesId!)).value;

    // When the reminders go: an all-day event's as the days before, at 6 PM.
    // None once it's over: they've all gone, or never will (#35).
    final reminders = event.endedBefore(DateTime.now())
        ? const <int>[]
        : event.allDay
        ? allDayReminders(event.reminderOffsets)
        : event.reminderOffsets;
    final otherZone = otherZoneLine(l10n, event, zone);
    // A game's or a scrimmage's (#183).
    final opponent = event.hasGameFields ? event.opponent?.trim() ?? '' : '';
    final arrive = event.hasGameFields && event.arriveMinutesBefore != null
        ? l10n.eventArrive(event.arriveMinutesBefore!)
        : null;
    // The bottom of the page (#185), under who's going: the event's
    // website last, only when it has one (the owner, 2026-12-11: "Only
    // show it on the events card if it is used", "the website link should
    // be at the bottom of the event's page"); the reminders right above
    // it ("move reminders box down towards the bottom right above the
    // website box"); and on a team its assignments over those
    // ("assignments should be at the bottom of the event's page/card for
    // teams, as well. right above the website field."). A group's
    // assignments stay with the details ("because its more likely that
    // they will have assignments").
    final website = event.website;
    final assignments = hasAssignmentsRow(ref, event, group, me);
    final assignmentsLast = group.hasPlayers;
    final remindersLine = reminders.isEmpty
        ? null
        : joinAnd(l10n, [for (final o in reminders) reminderLabel(l10n, o)]);

    // No fade over the end of the scroll: it dimmed the text under it
    // below 4.5:1.
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            _Hero(event: event, zone: zone),
            const SizedBox(height: 8),
            PageRows(
              children: [
                if (otherZone != null || arrive != null)
                  PageRow(
                    icon: AppIcons.time,
                    title: otherZone ?? arrive!,
                    subtitle: otherZone != null ? arrive : null,
                    subtitleMaxLines: null,
                  ),
                if (event.location case final loc?)
                  PageRow(
                    icon: AppIcons.location,
                    // A place pinned on Google Maps with no name or
                    // address of the coach's own says so (#145, #149).
                    title: placeLabel(l10n, loc) ?? '',
                    // Where exactly, once there: "Field 4" (#163).
                    subtitle: loc.note.isEmpty ? null : loc.note,
                    subtitleMaxLines: null,
                    // A blue push button (#85).
                    trailing: FilledButton.icon(
                      style: GumdropButtons.of(context).accent(
                        c.blueRaspberry,
                        height: 42,
                        padding: const EdgeInsets.fromLTRB(9, 0, 10, 0),
                      ),
                      onPressed: () => unawaited(openDirections(ref, loc)),
                      icon: const Icon(AppIcons.directions, size: 18),
                      label: Text(l10n.eventDirections),
                    ),
                  ),
                // The address in a block of its own under the place, clear
                // of Directions, to read or copy (#163); a place with no
                // name already shows it above.
                if (event.location case final loc?
                    when loc.name.isNotEmpty && loc.address.isNotEmpty)
                  SelectionArea(
                    child: PageRow(
                      icon: AppIcons.address,
                      title: loc.address,
                      semanticsLabel: l10n.eventAddressLine(loc.address),
                    ),
                  ),
                // A pinned place with no address typed shows the one
                // Google has for it now, with Google's name under it
                // (#165).
                if (googleAddressOf(ref, event.location) case final found?)
                  SelectionArea(
                    child: PageRow(
                      icon: AppIcons.address,
                      title: found.full,
                      subtitle: GoogleMapsCredit.words,
                      subtitleSpan: TextSpan(
                        text: GoogleMapsCredit.words,
                        style: GoogleMapsCredit.style(
                          onDark: GoogleMapsCredit.darkUnder(c.textOnPage),
                        ),
                      ),
                      semanticsLabel: l10n.eventAddressGoogleLine(found.full),
                    ),
                  ),
                if (series != null)
                  PageRow(
                    icon: AppIcons.repeat,
                    title: repeatsLine(l10n, series.recurrence),
                  ),
                // The opponent, when the title doesn't already say, by the
                // game's flag or the scrimmage's swords (#183).
                if (opponent.isNotEmpty && !event.title.contains(opponent))
                  PageRow(
                    icon: typeIcon(event.type),
                    title: l10n.eventOpponentLine(opponent),
                  ),
                if (event.description.isNotEmpty)
                  SelectionArea(
                    child: PageRow(
                      icon: AppIcons.notes,
                      title: event.description,
                    ),
                  ),
                // Snacks, drinks, a scorekeeper (SCHED-15): here in a
                // group, at the bottom on a team (#185).
                if (assignments && !assignmentsLast)
                  AssignmentsRow(event: event, group: group, me: me),
              ],
            ),
            _RsvpSection(event: event, group: group, me: me),
            if ((assignments && assignmentsLast) ||
                remindersLine != null ||
                website != null)
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: PageRows(
                  children: [
                    if (assignments && assignmentsLast)
                      AssignmentsRow(event: event, group: group, me: me),
                    if (remindersLine != null)
                      PageRow(
                        icon: AppIcons.reminder,
                        title: event.allDay
                            ? l10n.eventRemindersAllDayLine(remindersLine)
                            : l10n.eventRemindersLine(remindersLine),
                      ),
                    if (website != null) _WebsiteRow(link: website),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The event's website, the last row of its page (#185): "Website" over
/// the address without its "https://", so where it goes is read before
/// it's tapped. A tap opens it in the device's own browser, a new tab on
/// the web ([openWebsite]).
class _WebsiteRow extends ConsumerWidget {
  const new({required this.link});

  /// An http or https link, as [websiteOf] read it.
  final String link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shown = websiteLabel(link);
    return PageRow(
      icon: AppIcons.link,
      title: l10n.eventWebsite,
      subtitle: shown,
      subtitleMaxLines: 2,
      semanticsLabel: l10n.eventWebsiteOpens(shown),
      // It leaves the app: the arrow out of the box, not the chevron.
      trailing: Icon(
        AppIcons.openInNew,
        size: 20,
        color: GumdropColors.of(context).textMutedOnPage,
      ),
      onTap: () => unawaited(openWebsite(context, ref, link)),
    );
  }
}

/// The top of the event (SPEC §7.3; Boot Camp Mix, #85): the kind on a
/// mustard tag ("GAME · HOME") with how soon on a starburst at the right,
/// the opponent's initial on a round red badge beside the title in white
/// bubbly letters in a thick ink outline, turned a little (or the title
/// alone), and when, in an ink-outlined box, bubbly too (Team Shirt, #104;
/// the tag and the starburst keep the stencil). A long word steps the size
/// down, so no word ever breaks in two (#74), and so does a longer title,
/// to stay on a line or two and leave the screen to what's under it
/// (#184).
class _Hero extends StatelessWidget {
  const new({required this.event, required this.zone});

  final Event event;
  final String zone;

  /// The title's sizes, largest first (#74: no word broken in two). The
  /// largest is nine tenths of the stencil's, as the bubbly letters are
  /// wider (#104); 26 came with #184.
  static const titleSizes = [46.0, 40.0, 34.0, 29.0, 26.0, 24.0];

  /// The lines the title may take at [size] (#184, the owner 2026-12-11,
  /// of "Scrimmage vs. CHEF middle school" at 46 on four lines of his
  /// phone: "make the title of the event card take up much less vertical
  /// space on the screen so that i dont have to scroll down as far to get
  /// to the content", and then "the size of the text can be that big if
  /// it's a short title but has to shrink as more characters are added"):
  /// one while it's big, two from 29 down, so a longer title steps down
  /// through [titleSizes] and is never much taller than a short one. Only
  /// one too long for two lines at the smallest size takes more.
  static int titleLines(double size) => size >= 34 ? 1 : 2;

  /// How far the title is turned, 2 degrees up to the right.
  static const double _titleTurn = 2 * math.pi / 180;

  /// The room kept between the title's capitals and the row of the
  /// countdown's starburst over them, whose spikes and lip hang a little
  /// under it.
  static const double _burstClear = 3;

  /// The countdown's starburst: how wide and tall at the usual text size,
  /// and how far it's turned, in degrees (its right end the lower one).
  static const double _burstWidth = 104;
  static const double _burstHeight = 47;
  static const double _burstTurn = 7;

  /// The tag's lettering, and the least room between the tag and the
  /// countdown.
  static const double _tagSize = 13.5;
  static const double _tagGap = 8;

  /// How far in from the header's edge the tag starts.
  static const double _tagInset = 3;

  /// How far the countdown grows with the text size (#132,
  /// [StickerScale]) in a header [width] wide: as far as the text size
  /// asks, or less where it would crowd the tag beside it (a long one,
  /// "SCRIMMAGE · AWAY", at larger text on a narrow phone), which keeps
  /// its letters.
  static double _burstScale(
    BuildContext context,
    double width,
    String eyebrow,
  ) => StickerScale.within(
    StickerScale.of(context),
    spare:
        width -
        _tagInset -
        CampTag.widthOf(context, eyebrow, size: _tagSize) -
        _tagGap -
        _burstWidth,
    grows: _burstWidth,
  );

  /// The least room the tag takes at the left of the countdown's row
  /// (three letters and its padding), so where the countdown can't be.
  static const double _tagAtLeast = 40;

  /// The opponent's crest, a ball this wide, and the room between it and
  /// the title.
  static const double _crestSize = 50;
  static const double _crestGap = 13;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final opponent = event.hasGameFields ? event.opponent?.trim() ?? '' : '';
    final soon = _soonLabel(l10n, event, zone);
    final ended = event.endedBefore(DateTime.now());
    // The countdown's starburst fills the tag's row down to the title;
    // Canceled and Ended, small pills, leave room under them.
    final countdown = !event.isCanceled && !ended && soon != null;
    final eyebrow = eventKindLabel(l10n, event);
    final strike = event.isCanceled ? TextDecoration.lineThrough : null;
    // The crest only for a title that's the opponent ("vs. Eagles",
    // "@ Eagles", and a scrimmage's "Scrimmage vs. Eagles", #183); any
    // other title is shown alone.
    final match = opponent.isEmpty
        ? null
        : RegExp(
            r'^\s*(?:Scrimmage\s+)?(vs\.?|@)?\s*' +
                RegExp.escape(opponent) +
                r'\s*$',
          ).firstMatch(event.title);
    final crestName = match == null ? null : opponent;
    // "vs." or "@" kept on the line of the name's first word by a no-break
    // space (#74).
    final shown = match?.group(1) == null
        ? event.title
        : event.title.replaceFirstMapped(
            RegExp(r'^\s*((?:Scrimmage\s+)?(?:vs\.?|@))\s+'),
            (m) => '${m.group(1)}\u00A0',
          );
    final stencil = TextStyle(
      fontFamily: AppFonts.stencil,
      fontWeight: FontWeight.w900,
      color: c.ink,
    );
    final bubbly = TextStyle(
      fontFamily: AppFonts.bubbly,
      fontFamilyFallback: AppFonts.bubblyFallback,
      fontWeight: AppFonts.displayWeight,
      color: c.ink,
    );
    // The crest, a glossy ball on a 5 px lip of its darker shade (#98).
    final crest = crestName == null
        ? null
        : ExcludeSemantics(
            child: CandyBox(
              color: c.tangerine.face,
              lip: c.tangerine.lip,
              radius: _crestSize / 2,
              outline: 3,
              depth: 5,
              shine: const Rect.fromLTWH(8, 7, 13, 7),
              shineColor: Candy.ballShineOn(c.tangerine.face),
              ball: true,
              width: _crestSize,
              height: _crestSize,
              alignment: Alignment.center,
              child: Text(
                crestName.characters.first.toUpperCase(),
                textScaler: TextScaler.noScaling,
                // The crest's letter is stamped on: the stencil.
                style: stencil.copyWith(
                  fontSize: 28,
                  height: 1,
                  color: c.inkOn(c.tangerine),
                ),
              ),
            ),
          );
    // The title, alone or beside the crest.
    final title = LayoutBuilder(
      builder: (context, box) {
        TextStyle titleAt(double size) => bubbly.copyWith(
          fontSize: size,
          // Room for the small letters' tails under the thick outline.
          height: (size + 6) / size,
          letterSpacing: AppFonts.bubblySpacing(size),
          decoration: strike,
          decorationColor: c.ink,
          decorationThickness: 2,
        );
        // Room for the outline and the turn: the title is sized for this
        // width and wraps at it, so it's drawn on the lines it was sized
        // by (#184).
        const edge = 8.0;
        final width =
            box.maxWidth - (crest == null ? 0 : _crestSize + _crestGap) - edge;
        final size = wholeWordSize(
          context,
          maxWidth: width,
          sizes: titleSizes,
          words: (size) => [
            for (final word in shown.split(' '))
              if (word.isNotEmpty) TextSpan(text: word, style: titleAt(size)),
          ],
          // And on a line while it's big, or two (#184).
          whole: (size) => TextSpan(text: shown, style: titleAt(size)),
          maxLines: titleLines,
        );
        // The turn lifts the end of the first line, and a longer title's
        // first line, smaller now, often runs on under the countdown
        // (#184). So under one the title, with its crest, starts lower by
        // as much of that lift as would bring its capitals, in their
        // outline, within [_burstClear] of the countdown's row.
        var drop = 0.0;
        if (countdown) {
          final scaler = MediaQuery.textScalerOf(context);
          // The countdown as big as it's drawn (#132): a bigger one is
          // wider, and its low end and its lip hang further under its
          // row (about 14 px for each 1.0 it grows).
          final grown = _burstScale(context, box.maxWidth, eyebrow);
          final burstWidth = _burstWidth * grown;
          final burstClear = _burstClear + 14 * (grown - 1);
          final painter = TextPainter(
            text: TextSpan(text: shown, style: titleAt(size)),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout(maxWidth: width);
          final first = painter.computeLineMetrics().firstOrNull;
          final height = painter.height;
          painter.dispose();
          if (first != null) {
            final lift = first.width * math.sin(_titleTurn);
            // From the line's top down to its capitals' top.
            final inset =
                first.ascent - AppFonts.bubblyCapHeight * scaler.scale(size);
            // A title shorter than its crest sits lower already, centered
            // beside it.
            final beside = crest == null
                ? 0.0
                : math.max(0, (_crestSize - height) / 2);
            // The countdown is right of its row's middle and of the tag,
            // and higher toward its left, as it's turned: a first line
            // that ends short of its middle has that much more room, so a
            // short title stays where it was.
            final end = box.maxWidth - width - edge + first.width;
            final middle =
                (box.maxWidth - burstWidth) / 2 + _tagAtLeast + burstWidth / 2;
            final spare =
                math.max(0, middle - end) *
                math.tan(_burstTurn * math.pi / 180);
            drop = math.max(
              0,
              lift - inset + size * 0.06 + burstClear - beside - spare,
            );
          }
        }
        final lettering = Padding(
          padding: const EdgeInsets.only(right: edge),
          child: Transform.rotate(
            angle: -_titleTurn,
            alignment: const Alignment(-1, 0.4),
            child: OutlinedText(
              shown,
              semanticsLabel: event.title,
              header: true,
              stroke: size * 0.12,
              shadow: size >= 34 ? 4 : 3,
              style: titleAt(size),
            ),
          ),
        );
        return Padding(
          padding: EdgeInsets.only(top: drop),
          child: crest == null
              ? lettering
              : Row(
                  children: [
                    crest,
                    const SizedBox(width: _crestGap),
                    Expanded(child: lettering),
                  ],
                ),
        );
      },
    );
    // The header's width says how big the countdown may be (#132).
    return LayoutBuilder(
      builder: (context, header) {
        final grown = _burstScale(context, header.maxWidth, eyebrow);
        // The tag and the space after it share what the countdown leaves
        // of the row, half each, which puts a short tag's countdown right
        // of the row's middle. A tag whose letters need more than its half
        // takes what they need (#132: at larger text "SCRIMMAGE" lost its
        // last letters with room to spare, and a bigger countdown would
        // take more), all but [_tagGap] at most, and its countdown sits
        // at the row's end, where a tag cut at its half put it.
        var tagShare = 1;
        var spaceShare = 1;
        if (soon != null && !event.isCanceled && !ended) {
          final free = header.maxWidth - _burstWidth * grown;
          // A pixel over, so a measure rounded down doesn't fade its last
          // letter.
          final needs =
              _tagInset + CampTag.widthOf(context, eyebrow, size: _tagSize) + 1;
          if (needs > free / 2 && free > _tagGap) {
            final share = math.min(needs, free - _tagGap);
            tagShare = (share * 100).ceil();
            spaceShare = math.max(1, ((free - share) * 100).floor());
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 49),
              child: Row(
                children: [
                  Flexible(
                    flex: tagShare,
                    child: Padding(
                      padding: const EdgeInsets.only(left: _tagInset, top: 4),
                      child: CampTag(eyebrow, size: _tagSize),
                    ),
                  ),
                  Spacer(flex: spaceShare),
                  if (event.isCanceled)
                    const CanceledBadge()
                  else if (ended)
                    const _EndedBadge()
                  else if (soon != null)
                    // The countdown, with two twinkles (#98), as big as the
                    // text size asks and the tag leaves room for (#132).
                    Twinkled(
                      spots: [
                        const TwinkleSpot(size: 22, right: -13, top: -11),
                        TwinkleSpot(
                          size: 14,
                          left: -12,
                          top: 27 * grown,
                          second: true,
                        ),
                      ],
                      child: Starburst(
                        width: _burstWidth * grown,
                        height: _burstHeight * grown,
                        turn: _burstTurn,
                        child: Text(
                          '${soon.toUpperCase()}!',
                          semanticsLabel: soon,
                          maxLines: 1,
                          textScaler: TextScaler.linear(grown),
                          style: stencil.copyWith(
                            fontSize: 14.5,
                            height: 1,
                            letterSpacing: 14.5 * 0.05,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            title,
            const SizedBox(height: 7),
            // When, in an ink-outlined box with corners of 11 (#98) on a hard
            // shadow, turned a little.
            Transform.rotate(
              angle: -1.2 * 3.141592653589793 / 180,
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 3, 11, 4),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: c.ink, width: 3),
                  // Sugar Rush's sits on a 5 px lip (#98).
                  boxShadow: GumdropStyle.of(context).panelShadows(
                    shadow: c.pageShadow,
                    ink: c.ink,
                    lip: 3,
                    depth: 5,
                  ),
                ),
                child: Text(
                  [
                    if (!event.allDay)
                      dayLabel(l10n, ZonedTime.wallClock(zone, event.startAt)),
                    timeRange(l10n, event, zone, withDay: event.allDay),
                  ].join(' · '),
                  // A date, in the bubbly letters (#104).
                  style: bubbly.copyWith(
                    fontSize: 16,
                    height: 24 / 16,
                    letterSpacing: AppFonts.bubblySpacing(16),
                    color: c.card.textPrimary,
                  ),
                ),
              ),
            ),
            // Why it's off, as the person canceling it said (#171).
            if (event.isCanceled && event.cancelNote.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 3, top: 12),
                child: Text(
                  event.cancelNote,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: c.textOnPage,
                    fontWeight: AppFonts.bold,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// "Today", "Tomorrow", "In 3 days" for an event in the next two weeks,
  /// counted in the viewer's [zone] (SET-7).
  static String? _soonLabel(AppLocalizations l10n, Event event, String zone) {
    final now = ZonedTime.wallClock(zone, DateTime.now());
    final today = DateTime.utc(now.year, now.month, now.day);
    final days = dayOf(event, zone).difference(today).inDays;
    if (days < 0 || days > 14) return null;
    return l10n.eventInDays(days);
  }
}

/// A menu item's words in the warning red (§7.2), as the menu draws it.
class _Danger extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(color: GumdropColors.of(context).cherry.text),
  );
}

/// "Ended" on the page of an event that's over (SCHED-4, #35): a quiet
/// pill in the well's color, so a past event never passes for an upcoming
/// one. Canceled wins over it.
class _EndedBadge extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: c.outline),
      ),
      child: Text(
        AppLocalizations.of(context).eventEnded,
        // A badge: the plain face's Black at 12 (Team Shirt, #104).
        style: GumdropStyle.of(context)
            .label(TextStyle(fontSize: 12, height: 1, color: c.textOnPage)),
      ),
    );
  }
}

/// My answer buttons, the counts, and who's coming (SCHED-4, SCHED-5).
class _RsvpSection extends ConsumerWidget {
  const new({required this.event, required this.group, required this.me});

  final Event event;
  final Group group;
  final Membership? me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = GumdropColors.of(context);
    // Text straight on the page (it differs from the cards').
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: c.textMutedOnPage,
    );
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: child,
    );

    if (!event.rsvpEnabled) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: padded(Text(l10n.eventRsvpsOff, style: muted)),
      );
    }

    final now = DateTime.now();
    final zone = ref.watch(viewerTimeZoneProvider).value ?? event.timeZone;
    // The answers that count: on a team, the players', and its coaches'
    // own once it turns Coaches RSVP too on (#199, [countedAnswers]).
    final rsvps = countedAnswersOn(
      group,
      ref.watch(eventRsvpsProvider(group.id, event.id)).value ?? const [],
    );
    final roster = ref.watch(rosterProvider(group.id)).value ?? const [];
    // On a team players have answers, and its coaches when they RSVP too;
    // in a group, which has no players, everyone answers for themselves
    // (PLAYER-6, TEAM-14).
    final isTeam = group.hasPlayers;
    final playersAsync = isTeam ? ref.watch(playersProvider(group.id)) : null;
    final linksAsync = isTeam
        ? ref.watch(guardianLinksProvider(group.id))
        : null;
    // Until a team's players and links are in, who I answer for and
    // whether it has players aren't known: nothing shows yet, so no empty
    // state flashes by (an admin's Add players, a guardian's "only
    // players"). A stream that fails falls back to no players or links, so
    // the section still shows.
    bool loading(AsyncValue<Object?>? v) =>
        v != null && v.isLoading && !v.hasValue && !v.hasError;
    if (loading(playersAsync) || loading(linksAsync)) {
      return const SizedBox.shrink();
    }
    final players = playersAsync?.value ?? const <Player>[];
    final links = linksAsync?.value ?? const <GuardianLink>[];
    final mine = ref.watch(myParticipantsProvider(group.id));
    final open = canAnswerNow(event, group, me, now);
    // Super admins answer for anyone too, on any team (§3).
    final isAdmin =
        (me?.isAdmin ?? false) ||
        (ref.watch(authUserProvider).value?.isSuperAdmin ?? false);
    final allowMaybe = group.settings.allowMaybe;
    final everyone = eventParticipants(
      roster,
      players,
      isTeam: isTeam,
      links: links,
      coachesRsvp: group.asksCoaches,
    );
    final activePlayers = everyone.main.length;
    // The coaches who answer for themselves (#199), counted and listed
    // apart from the players.
    final coaches = everyone.coaches;
    // Who I answer for: my players, each on a row, and me as a coach, asked
    // on my own ("Are you coaching?").
    final myPlayers = [
      for (final p in mine)
        if (!p.isCoach) p,
    ];
    final meAsCoach = mine.where((p) => p.isCoach).firstOrNull;
    // Someone on a team with nobody to answer for, as every "Who are you
    // here for?" prompt tests it ([myPlayerPickProvider]): told who they're
    // waiting on, or, on a team with players, given the next step
    // (PLAYER-3, spec 6.3).
    final pick = isTeam && !isAdmin && mine.isEmpty
        ? ref.watch(myPlayerPickProvider(group.id))
        : const PlayerPick();
    final waiting = pick.stage == PlayerPickStage.waiting;
    final pointToWho = pick.unlinked && activePlayers > 0 && !event.isCanceled;
    // A team with no players takes no answers yet: its admins are told how
    // to start (PLAYER-6). Others, and everyone on an archived team, see no
    // section, unless their claim waits (spec 6.3) or its coaches answer
    // for themselves (#199).
    final noPlayers = isTeam && activePlayers == 0;
    if (noPlayers &&
        coaches.isEmpty &&
        !waiting &&
        (!isAdmin || group.isArchived)) {
      return const SizedBox.shrink();
    }
    final addPlayers =
        noPlayers && isAdmin && !group.isArchived && !event.isCanceled;

    // Admins set anyone's answer (SCHED-4).
    final canSet =
        isAdmin &&
        event.takesRsvps &&
        !group.isArchived &&
        (!isTeam || activePlayers > 0 || coaches.isNotEmpty);
    VoidCallback? setFor(Participant p) => canSet
        ? () => unawaited(_setRsvpFor(context, ref, event, group, p))
        : null;

    Membership? memberOf(String uid) =>
        roster.where((m) => m.uid.value == uid).firstOrNull;
    String nameOf(String uid) => memberOf(uid)?.shortName ?? l10n.formerMember;
    // The member who is [p]: themselves in a group, a player's self link on
    // a team (PLAYER-3).
    String? selfOf(Participant p) =>
        p.isPlayer ? selfLinkOf(PlayerId(p.id), links)?.uid.value : p.id;

    // The count tiles (design §3.16): the players' answers on a team,
    // everyone's in a group.
    final counted = isTeam ? everyone.main : everyone.staff;
    final tally = <RsvpStatus?, int>{};
    for (final p in counted) {
      final s = answerOf(rsvps, p.id)?.status;
      tally[s] = (tally[s] ?? 0) + 1;
    }
    final coachesGoing = coaches
        .where((p) => answerOf(rsvps, p.id)?.status == RsvpStatus.going)
        .length;
    // The notes I may read (#198): everyone's for admins and coaches, my
    // own people's for the rest.
    final notes =
        ref.watch(eventRsvpNotesProvider(group.id, event.id)).value ??
        const <String, RsvpNote>{};
    final countLine = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 14,
      height: 19 / 14,
      color: c.textMutedOnPage,
    );
    final asking = !event.isCanceled && mine.isNotEmpty;
    // Nothing would sit under the heading, like for an admin who answers
    // for nobody (spec 6.3): no section, and Who's going comes first.
    final bare =
        mine.isEmpty &&
        !addPlayers &&
        !waiting &&
        !pointToWho &&
        !event.isCanceled &&
        event.rsvpDeadline == null;

    // A question over answer buttons: 14 above it (SPEC §7.3).
    Widget question(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 10),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: 23,
            height: 28 / 23,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Only when there's a section. My players are asked about first;
        // a coach with none is asked "Are you coaching?" here.
        if (!bare)
          question(
            asking
                ? rsvpHeading(l10n, myPlayers.isEmpty ? mine : myPlayers)
                : l10n.eventRsvpTitle,
          ),
        if (addPlayers)
          padded(
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.sm,
              children: [
                Text(l10n.rsvpAddPlayersFirst, style: muted),
                TextButton(
                  // Add players goes back here, by the event's name (#14).
                  onPressed: () => context.push(
                    '/g/${group.id.value}/players/add',
                    extra: BackLabel(event.title),
                  ),
                  child: Text(l10n.rsvpAddPlayersAction),
                ),
              ],
            ),
          )
        else if (waiting)
          padded(Text(playerPickWaitingText(l10n, pick), style: muted))
        // A coach, or someone who said they're here for no player: the
        // rule, and a quiet way to say otherwise.
        else if (pointToWho && pick.stage == PlayerPickStage.adult)
          padded(
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.sm,
              children: [
                Text(
                  // Coaches have their own where the team asks them (#199).
                  group.asksCoaches
                      ? l10n.rsvpPlayersAndCoachesOnly
                      : l10n.rsvpPlayersOnly,
                  style: muted,
                ),
                TextButton(
                  onPressed: () => openPlayerPick(context, group.id),
                  child: Text(l10n.whoAreYouHereFor),
                ),
              ],
            ),
          )
        // Anyone else not linked yet: the next step, as a real button
        // (owner's go 2026-11-16).
        else if (pointToWho)
          padded(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.playerPickToAnswer, style: muted),
                const SizedBox(height: Space.sm),
                FilledButton(
                  onPressed: () => openPlayerPick(context, group.id),
                  child: Text(l10n.pickMyPlayer),
                ),
              ],
            ),
          ),
        if (event.isCanceled)
          padded(Text(l10n.eventRsvpClosed, style: muted))
        else if (event.rsvpDeadline != null)
          padded(
            Text(
              event.deadlinePassedAt(now)
                  ? l10n.eventDeadlinePassed
                  : l10n.eventDeadlineOn(
                      '${dayLabel(l10n, ZonedTime.wallClock(zone, event.rsvpDeadline!))} '
                      '${timeIn(l10n, event.rsvpDeadline!, zone)}',
                    ),
              style: muted,
            ),
          ),
        // Canceled events take no answers (SCHED-7). Each player I answer
        // for has their own row, with no all-players shortcut (PLAYER-11).
        if (!event.isCanceled)
          for (final p in myPlayers)
            padded(
              RsvpButtons(
                event: event,
                participant: p,
                answer: answerOf(rsvps, p.id),
                // One person is named by the heading ("Is Noah going?").
                label: myPlayers.length > 1
                    ? rsvpRowLabel(l10n, p, myPlayers.length)
                    : null,
                enabled: open,
                allowMaybe: allowMaybe,
              ),
            ),
        // A coach's own answer (#199), asked apart from their players':
        // "Is Luke going?", then "Are you coaching?".
        if (meAsCoach case final p? when !event.isCanceled) ...[
          if (myPlayers.isNotEmpty) question(l10n.eventAreYouCoaching),
          padded(
            RsvpButtons(
              event: event,
              participant: p,
              answer: answerOf(rsvps, p.id),
              enabled: open,
              allowMaybe: allowMaybe,
            ),
          ),
        ],
        // Who's going: the counts, then the people by answer; nothing on a
        // team with no players yet.
        if (counted.isNotEmpty) ...[
          // With no section, the details' last hairline is the line above,
          // as this one is after a section: RSVP for a player's 48 px row
          // centers the heading 9 lower, about a section's 14 (SPEC §7.3),
          // and without it the heading is 14 down.
          if (!bare) ...[
            const SizedBox(height: 14),
            Container(height: 1, color: c.divider),
          ],
          Padding(
            padding: EdgeInsets.only(top: bare && !canSet ? 14 : 6),
            // Side by side while both fit, the button at the right; with
            // large text or a small phone the button goes under the
            // heading, rather than squeezing both onto two lines each (#74).
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      // On an event that's over, what people said, not who
                      // is going (#35).
                      event.endedBefore(DateTime.now())
                          ? l10n.eventWhoSaidGoing
                          : l10n.eventWhosGoing,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 23,
                        height: 28 / 23,
                      ),
                    ),
                  ),
                  if (canSet)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => unawaited(
                        _setRsvpForSomeone(context, ref, event, group),
                      ),
                      icon: const Icon(AppIcons.roster, size: 20),
                      label: Text(
                        isTeam ? l10n.eventRsvpForPlayer : l10n.eventSetRsvpFor,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, box) {
              final counts = [
                for (final s in [
                  RsvpStatus.going,
                  if (allowMaybe || (tally[RsvpStatus.maybe] ?? 0) > 0)
                    RsvpStatus.maybe,
                  RsvpStatus.notGoing,
                  null,
                ])
                  _Count(
                    count: tally[s] ?? 0,
                    twinkle: s == RsvpStatus.going,
                    label: s == null ? l10n.rsvpNoReply : statusLabel(l10n, s),
                    // Boot Camp Mix (#85): the answer's own color, in
                    // an ink outline.
                    color: switch (s) {
                      RsvpStatus.going => c.mint.face,
                      RsvpStatus.maybe => c.lemon.face,
                      RsvpStatus.notGoing => CampPalette.cantGo,
                      null =>
                        c.roles.palette.text == c.ink
                            ? CampPalette.titleFill
                            : c.roles.palette.text,
                    },
                  ),
              ];
              // Each count's share of the row goes by how wide it is
              // (#132): at 12.5 "CAN'T GO" and "NO REPLY" need more of
              // it than "GOING", and in equal shares they ran together
              // at larger text. Where the row can't hold every label on
              // a line (a narrow phone at large text) the shares are
              // equal, as they were, and the long labels wrap in them.
              final widths = [
                for (final count in counts) count.widthOf(context) + _Count.gap,
              ];
              final fits =
                  widths.fold<double>(0, (a, b) => a + b) <= box.maxWidth;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, count) in counts.indexed)
                    Expanded(
                      flex: fits ? (widths[i] * 100).round() : 1,
                      child: count,
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            isTeam
                ? l10n.rsvpPlayersGoing(
                    tally[RsvpStatus.going] ?? 0,
                    activePlayers,
                  )
                : l10n.rsvpMembersGoing(
                    tally[RsvpStatus.going] ?? 0,
                    group.memberCount,
                  ),
            style: countLine,
          ),
          // The coaches, counted apart (#199): "2 of 3 coaches going".
          if (coaches.isNotEmpty)
            Text(
              l10n.rsvpCoachesGoing(coachesGoing, coaches.length),
              style: countLine,
            ),
        ],
        // The tiles say the counts; the groups below say who.
        _AttendeeGroups(
          people: counted,
          rsvps: rsvps,
          notes: notes,
          allowMaybe: allowMaybe,
          nameOf: nameOf,
          selfOf: selfOf,
          // Their picked icon color, from the member who is them (§7.2).
          colorOf: (p) => switch (selfOf(p)) {
            final uid? => memberOf(uid)?.avatarColor,
            null => null,
          },
          onTap: setFor,
        ),
        // The coaches who answer for themselves (#199), each with their
        // answer, under the players and apart from them.
        if (coaches.isNotEmpty)
          _CoachList(
            coaches: coaches,
            rsvps: rsvps,
            notes: notes,
            // With no players above it, their count sits here.
            going: counted.isEmpty ? coachesGoing : null,
            nameOf: nameOf,
            colorOf: (p) => memberOf(p.id)?.avatarColor,
            onTap: setFor,
            onSetForSomeone: canSet
                ? () => unawaited(
                    _setRsvpForSomeone(
                      context,
                      ref,
                      event,
                      group,
                      coaches: true,
                    ),
                  )
                : null,
          ),
      ],
    );
  }
}

/// Big Going / Maybe / Not going buttons for one person, with an optional
/// note ("Leaving at halftime") on the event's page (SCHED-5, #198): Add a
/// note once there's an answer, then the note under the buttons with Edit
/// note. The note is its own record, which only the person, whoever answers
/// for them, and the team's admins and coaches read, and it stays when the
/// answer is cleared or changed, until it's edited. Everywhere
/// they show (the event's page, the chat's event card, the schedule list,
/// and Your schedule) tapping the chosen answer again clears it, back to
/// "No reply", followed by "Answer cleared · Undo", so a double tap that
/// clears an answer is never silent (#44).
class RsvpButtons extends ConsumerWidget {
  const new({
    required this.event,
    required this.participant,
    required this.answer,
    required this.enabled,
    this.label,
    this.allowMaybe = true,
    this.compact = false,
    super.key,
  });

  final Event event;
  final Participant participant;
  final Rsvp? answer;
  final bool enabled;

  /// "Emma #7" for a player, "You" beside players; null when it's only me.
  final String? label;
  final bool allowMaybe;

  /// The chat card's smaller buttons (SPEC §5.4): no icons and no note,
  /// which the event's page has.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final current = answer?.status;
    final statuses = [
      RsvpStatus.going,
      if (allowMaybe || current == RsvpStatus.maybe) RsvpStatus.maybe,
      RsvpStatus.notGoing,
    ];
    // The chat card's buttons have no note (SPEC §5.4).
    final note = compact
        ? ''
        : ref
                  .watch(eventRsvpNotesProvider(event.groupId, event.id))
                  .value?[participant.id]
                  ?.note ??
              '';
    void pick(RsvpStatus s) {
      Haptics.selection();
      unawaited(_answer(context, ref, s));
    }

    final onChanged = enabled ? pick : null;
    // One rule everywhere (#44): a tap on the chosen answer clears it, and
    // the snack bar's Undo puts back the answer and its note.
    final onCleared = enabled
        ? () => unawaited(
            clearRsvpWithFeedback(
              context,
              ref,
              event,
              participant,
              previous: answer,
            ),
          )
        : null;
    if (compact) {
      return _CardRsvpRow(
        label: label,
        semanticName: participant.shownName,
        // Nothing left to do once it can't be answered: no coral dot (#53).
        unanswered: current == null && enabled,
        pills: statuses.length,
        choice: RsvpChoice(
          statuses: statuses,
          current: current,
          compact: true,
          onChanged: onChanged,
          onCleared: onCleared,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm, bottom: Space.xs),
            // A person's name: the plain face's Black (#104).
            child: Text(label!, style: theme.textTheme.labelLarge),
          ),
        RsvpChoice(
          statuses: statuses,
          current: current,
          compact: compact,
          onChanged: onChanged,
          onCleared: onCleared,
        ),
        if (note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: RsvpNoteLine(note: note, size: 15),
          ),
        // Add a note once there's an answer, and edit one that's there,
        // answered or not (#198: it stays when the answer is cleared).
        // There's no separate Clear link: tapping the chosen answer again
        // clears it, as everywhere (#44).
        if (!compact && enabled && (current != null || note.isNotEmpty))
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => unawaited(_editNote(context, ref, note)),
                icon: const Icon(AppIcons.edit, size: 18),
                label: Text(
                  note.isNotEmpty ? l10n.eventEditNote : l10n.eventAddNote,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    RsvpStatus status,
  ) => setRsvpWithFeedback(
    context,
    ref,
    event,
    RsvpAnswer(participant: participant, status: status),
  );

  Future<void> _editNote(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final note = await showCardDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(initial: current),
    );
    if (note == null || note.trim() == current || !context.mounted) return;
    await setNoteWithFeedback(context, ref, event, participant, note);
  }
}

/// A note on an answer (#198) as it shows under the person: the note icon,
/// then its words in [size], two lines at most. Screen readers hear "Note:
/// Have to leave early".
class RsvpNoteLine extends StatelessWidget {
  const new({required this.note, this.size = 15, super.key});

  final String note;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final style = TextStyle(
      fontFamily: AppFonts.body,
      fontSize: size,
      height: (size + 5) / size,
      fontWeight: AppFonts.reading,
      color: c.textOnPage,
    );
    return Semantics(
      label: AppLocalizations.of(context).eventNoteLabel(note),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            // The icon on the first line's middle.
            padding: EdgeInsets.only(
              top: MediaQuery.textScalerOf(context).scale(size + 5) / 2 - 8,
            ),
            child: Icon(AppIcons.rsvpNote, size: 16, color: c.textMutedOnPage),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

/// Writes [participant]'s note on [event] (#198), or removes it when it's
/// empty, and says so if it's refused or fails.
Future<void> setNoteWithFeedback(
  BuildContext context,
  WidgetRef ref,
  Event event,
  Participant participant,
  String note,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final uid = ref.read(authUserProvider).value?.uid;
  if (uid == null) return;
  try {
    await ref
        .read(rsvpRepositoryProvider)
        .setNote(event, participant, note, by: UserId(uid));
  } on AppFailure catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            e is PermissionDenied
                ? l10n.eventRsvpRefused
                : l10n.eventNoteFailed,
          ),
        ),
      );
  }
}

/// Writes an answer and says so if it's refused or fails.
Future<void> setRsvpWithFeedback(
  BuildContext context,
  WidgetRef ref,
  Event event,
  RsvpAnswer answer,
) async {
  final l10n = AppLocalizations.of(context);
  final uid = ref.read(authUserProvider).value?.uid;
  if (uid == null) return;
  try {
    await ref
        .read(rsvpRepositoryProvider)
        .setRsvp(event, answer, by: UserId(uid));
  } on AppFailure catch (e) {
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      e is PermissionDenied ? l10n.eventRsvpRefused : l10n.eventRsvpFailed,
    );
  }
}

/// Clears [participant]'s answer (SCHED-5) and says so: "Answer cleared"
/// with Undo, which writes [previous]'s answer back (#44), or why it was
/// refused or failed. Its note stays (#198).
///
/// The repository, the uid, the messenger, and the words are taken before
/// anything is awaited: once the answer is gone its buttons may rebuild or
/// leave (an event card scrolled away, say), and Undo still has to work.
Future<void> clearRsvpWithFeedback(
  BuildContext context,
  WidgetRef ref,
  Event event,
  Participant participant, {
  Rsvp? previous,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final repo = ref.read(rsvpRepositoryProvider);
  final uid = ref.read(authUserProvider).value?.uid;
  Haptics.selection();
  try {
    await repo.clearRsvp(event, participant);
  } on AppFailure catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            e is PermissionDenied
                ? l10n.eventRsvpRefused
                : l10n.eventRsvpFailed,
          ),
        ),
      );
    return;
  }
  // Nothing to put back: no Undo, only the word that it's cleared.
  final undo = previous == null || uid == null
      ? null
      : SnackBarAction(
          label: l10n.eventAnswerClearedUndo,
          onPressed: () => unawaited(
            _restoreRsvp(
              repo,
              messenger,
              l10n,
              event,
              // Its note was never taken off (#198).
              RsvpAnswer(participant: participant, status: previous.status),
              UserId(uid),
            ),
          ),
        );
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l10n.eventAnswerCleared),
        action: undo,
        // Long enough to notice a slip and reach Undo, then it goes on its
        // own like any other snack bar, rather than waiting to be closed.
        duration: const Duration(seconds: 6),
        persist: false,
      ),
    );
}

/// Undo for a cleared answer (#44): writes it back, and says so if the
/// rules refuse (the deadline passed in between) or it fails.
Future<void> _restoreRsvp(
  RsvpRepository repo,
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  Event event,
  RsvpAnswer answer,
  UserId by,
) async {
  Haptics.selection();
  try {
    await repo.setRsvp(event, answer, by: by);
  } on AppFailure catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            e is PermissionDenied
                ? l10n.eventRsvpRefused
                : l10n.eventRsvpFailed,
          ),
        ),
      );
  }
}

/// One count on the event screen (SPEC §7.3; #85): the number in big
/// bubbly letters (Team Shirt, #104) in its answer's color, and its label
/// in small capitals under it.
class _Count extends StatelessWidget {
  const new({
    required this.count,
    required this.label,
    required this.color,
    this.twinkle = false,
  });

  final int count;
  final String label;
  final Color color;

  /// Whether a twinkle marks it when it's more than none: Going's (#98).
  final bool twinkle;

  /// The label's size: 12.5 (#132; 11 before). Spaced capitals are the
  /// hardest small text to read, and these say who's coming.
  static const double labelSize = 12.5;

  /// The least room between one count and the next.
  static const double gap = 10;

  /// The number's lettering, and the ink stroke around it.
  static const TextStyle _number = TextStyle(
    fontSize: 40,
    height: 1,
    letterSpacing: 0,
  );
  static const double _stroke = 5;

  /// The label's lettering: the plain face's capitals (#104), on the 16
  /// px line it had at 11.
  static TextStyle _label(Color? color) => GumdropStyle.caps(
    TextStyle(fontSize: labelSize, height: 16 / labelSize, color: color),
  );

  /// How wide it is with its label on one line, at the text size at
  /// [context]: the wider of its label and its number in its outline.
  double widthOf(BuildContext context) {
    double across(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return math.max(
      across(label.toUpperCase(), _label(null)),
      across('$count', _number.copyWith(fontFamily: AppFonts.display)) +
          _stroke,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Somebody's going: a twinkle by the count (#98).
          Twinkled(
            spots: [
              if (twinkle && count > 0)
                const TwinkleSpot(size: 18, right: -22, top: -6, second: true),
            ],
            child: OutlinedText(
              '$count',
              fill: color,
              stroke: _stroke,
              // A count in the bubbly letters (Team Shirt, #104).
              style: _number,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label.toUpperCase(),
            semanticsLabel: label,
            style: _label(c.textOnPage),
          ),
        ],
      ),
    );
  }
}

/// The people by answer (SPEC §7.3; Boot Camp Mix, #85): an ink label for
/// each answer in its color with its dot ("GOING · 10"), then a row per
/// person, their dog tag hanging from the ball chain that rules off the
/// row.
class _AttendeeGroups extends StatelessWidget {
  const new({
    required this.people,
    required this.rsvps,
    required this.notes,
    required this.allowMaybe,
    required this.nameOf,
    required this.selfOf,
    required this.colorOf,
    this.onTap,
  });

  final List<Participant> people;
  final List<Rsvp> rsvps;

  /// The notes on their answers I may read, by participant ID (#198).
  final Map<String, RsvpNote> notes;
  final bool allowMaybe;
  final String Function(String uid) nameOf;

  /// The uid of the member who is this person, if any.
  final String? Function(Participant) selfOf;

  /// This person's picked icon color, if any.
  final AvatarColor? Function(Participant) colorOf;

  /// Admins: what tapping this person does (set their answer, SCHED-4),
  /// or null when their row isn't tappable.
  final VoidCallback? Function(Participant)? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    final byStatus = <RsvpStatus?, List<(Participant, Rsvp?)>>{};
    for (final p in people) {
      final r = answerOf(rsvps, p.id);
      (byStatus[r?.status] ??= []).add((p, r));
    }
    final groups = [
      RsvpStatus.going,
      if (allowMaybe || (byStatus[RsvpStatus.maybe]?.isNotEmpty ?? false))
        RsvpStatus.maybe,
      RsvpStatus.notGoing,
      null,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in groups)
          if (byStatus[s] case final list? when list.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: _GroupLabel(
                // "No reply", as the count above it says.
                text:
                    '${s == null ? l10n.rsvpNoReply : statusLabel(l10n, s)}'
                    ' · ${list.length}',
                color: switch (s) {
                  null =>
                    c.roles.palette.text == c.ink
                        ? CampPalette.titleFill
                        : c.roles.palette.text,
                  RsvpStatus.notGoing => CampPalette.cantGo,
                  final s => statusAccent(context, s).face,
                },
              ),
            ),
            for (final (i, (p, r)) in list.indexed)
              _AttendeeRow(
                participant: p,
                rsvp: r,
                note: notes[p.id]?.note ?? '',
                color: colorOf(p),
                answeredBy: _answeredBy(l10n, p, r),
                onTap: onTap?.call(p),
                index: i,
              ),
          ],
      ],
    );
  }

  /// "Answered by Tasha R.", unless they answered for themselves: a member
  /// in a group, or an adult player through their self link (PLAYER-6).
  String? _answeredBy(AppLocalizations l10n, Participant p, Rsvp? r) {
    if (r == null || r.respondedBy.isEmpty) return null;
    if (r.respondedBy == selfOf(p)) return null;
    return l10n.eventAnsweredBy(nameOf(r.respondedBy));
  }
}

/// The coaches who answer for themselves on a team's event (#199, SCHED-4),
/// under the players and apart from them: a COACHES label, then a row for
/// each coach with their answer's mark, or "No reply". Admins tap a row to
/// set that coach's answer, or RSVP for a coach beside the label to pick
/// one, as RSVP for a player sits beside Who's going.
class _CoachList extends StatelessWidget {
  const new({
    required this.coaches,
    required this.rsvps,
    required this.notes,
    required this.nameOf,
    required this.colorOf,
    this.going,
    this.onTap,
    this.onSetForSomeone,
  });

  final List<Participant> coaches;
  final List<Rsvp> rsvps;

  /// The notes on their answers I may read, by participant ID (#198).
  final Map<String, RsvpNote> notes;
  final String Function(String uid) nameOf;

  /// A coach's picked icon color, if any.
  final AvatarColor? Function(Participant) colorOf;

  /// How many are going, said under the label where no players' count is
  /// above to say it ("1 of 2 coaches going"); null where one is.
  final int? going;

  /// Admins: what tapping a coach does (set their answer), or null.
  final VoidCallback? Function(Participant)? onTap;

  /// Admins: RSVP for a coach, or null when they can't.
  final VoidCallback? onSetForSomeone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GumdropColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: onSetForSomeone == null ? 14 : 6,
            bottom: onSetForSomeone == null ? 6 : 0,
          ),
          // Side by side while both fit; with large text or a small phone
          // the button goes under the label (#74).
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _GroupLabel(
                text: l10n.rosterCoaches,
                // The quiet color of "No reply": it names who, not an answer.
                color: c.roles.palette.text == c.ink
                    ? CampPalette.titleFill
                    : c.roles.palette.text,
                tight: true,
              ),
              if (onSetForSomeone != null)
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onSetForSomeone,
                  icon: const Icon(AppIcons.roster, size: 20),
                  label: Text(l10n.eventRsvpForCoach),
                ),
            ],
          ),
        ),
        if (going case final n?)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              l10n.rsvpCoachesGoing(n, coaches.length),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 14,
                height: 19 / 14,
                color: c.textMutedOnPage,
              ),
            ),
          ),
        for (final (i, p) in coaches.indexed)
          _AttendeeRow(
            participant: p,
            rsvp: answerOf(rsvps, p.id),
            note: notes[p.id]?.note ?? '',
            color: colorOf(p),
            answeredBy: switch (answerOf(rsvps, p.id)) {
              // An admin answered for them ("Answered by Dana K.").
              final r? when r.respondedBy.isNotEmpty && r.respondedBy != p.id =>
                l10n.eventAnsweredBy(nameOf(r.respondedBy)),
              _ => null,
            },
            noReply: l10n.rsvpNoReply,
            onTap: onTap?.call(p),
            index: i,
          ),
      ],
    );
  }
}

/// One person on the event (SPEC §7.3): their icon, name and number, their
/// note on a small line of its own when I may read it (#198), who
/// answered, and the answer's mark on the right. Admins tap it to set the
/// answer (SCHED-4).
class _AttendeeRow extends StatelessWidget {
  const new({
    required this.participant,
    required this.rsvp,
    required this.note,
    required this.answeredBy,
    required this.onTap,
    this.color,
    this.noReply,
    this.index = 0,
  });

  /// Down its group, so the tags swing one way, then the other.
  final int index;

  final Participant participant;
  final Rsvp? rsvp;

  /// Their note, or '' (#198).
  final String note;
  final String? answeredBy;
  final VoidCallback? onTap;

  /// "No reply", said where the answer's mark would be, in a list that
  /// isn't grouped by answer (the coaches', #199); null in one that is,
  /// whose label already says it.
  final String? noReply;

  /// Their picked icon color; null keeps the one picked from their ID.
  final AvatarColor? color;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    final s = rsvp?.status;
    final full = participant.shownName;
    final hash = full.lastIndexOf(' #');
    final name = hash > 0 ? full.substring(0, hash) : full;
    final number = hash > 0 ? full.substring(hash) : '';
    TextStyle body(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: AppFonts.body,
      fontSize: size,
      height: (size + 5) / size,
      fontWeight: weight,
      color: color,
    );
    final p = c.roles.palette;
    return FocusRingInk(
      onTap: onTap,
      child: CustomPaint(
        // The ball chain along the row's top, the tag hanging from it.
        painter: _BallChainPainter(color: p.ballChain),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 2.5, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DogTag.hanging(
                // Their initials, not the number's "#".
                name: name,
                colorKey: participant.id,
                color: color,
                turn: index.isEven ? -4 : 3,
                // Someone not coming, or not sure yet, hangs a plain tag.
                fill: s == RsvpStatus.going ? null : p.unansweredTag,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: name),
                            if (number.isNotEmpty)
                              TextSpan(
                                text: number,
                                style: body(
                                  17,
                                  AppFonts.reading,
                                  c.textMutedOnPage,
                                ),
                              ),
                          ],
                        ),
                        style: body(17, AppFonts.reading, c.textOnPage),
                      ),
                      if (note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: RsvpNoteLine(note: note, size: 14),
                        ),
                      if (answeredBy case final by?)
                        Text(
                          by,
                          style: body(14, AppFonts.reading, c.textMutedOnPage),
                        ),
                    ],
                  ),
                ),
              ),
              if (s != null) ...[
                const SizedBox(width: 12),
                // The answer as a badge in its color, with its icon: a
                // glossy ball, with no lip (#98).
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: CandyBox(
                    color: switch (s) {
                      RsvpStatus.notGoing => CampPalette.cantGo,
                      final s => statusAccent(context, s).face,
                    },
                    radius: 13,
                    depth: 0,
                    shine: const Rect.fromLTWH(3, 3, 6, 3.5),
                    shineColor: const Color(0xBFFFFFFF),
                    ball: true,
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    child: Icon(
                      statusIcon(s),
                      size: 15,
                      weight: 700,
                      color: c.ink,
                    ),
                  ),
                ),
              ] else if (noReply case final text?) ...[
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    text,
                    style: body(14, AppFonts.reading, c.textMutedOnPage),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// An answer's label over its people (#85): its name and count in the
/// plain face's small capitals (Team Shirt, #104) in [color] on an ink
/// block with corners of 8 (#98), with a dot in [color], turned -1.2°.
class _GroupLabel extends StatelessWidget {
  const new({required this.text, required this.color, this.tight = false});

  final String text;
  final Color color;

  /// Only as wide as its block, for a row it shares with a button (the
  /// coaches', #199); else it takes the row, with the block at its start.
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final c = GumdropColors.of(context);
    return Semantics(
      container: true,
      header: true,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: tight ? 1 : null,
        child: Transform.rotate(
          angle: -1.2 * 3.141592653589793 / 180,
          child: Container(
            decoration: BoxDecoration(
              color: c.ink,
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.fromLTRB(9, 2, 10, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    text.toUpperCase(),
                    semanticsLabel: text,
                    // A small capital label: Black at 12 (#104).
                    style: GumdropStyle.caps(
                      TextStyle(fontSize: 12, height: 21 / 12, color: color),
                    ),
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

/// The ball chain the dog tags hang from (#85): 1.4 px beads every 7 px
/// along the top of a players row.
class _BallChainPainter extends CustomPainter {
  new({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 5.5; x < size.width; x += 7) {
      canvas.drawCircle(Offset(x, 6.5), 1.4, paint);
    }
  }

  @override
  bool shouldRepaint(_BallChainPainter old) => old.color != color;
}

/// Admins: pick someone, then their answer (SCHED-4). On a team it's a
/// player, or with [coaches] one of the coaches who answer for themselves
/// ("RSVP for a coach", #199).
Future<void> _setRsvpForSomeone(
  BuildContext context,
  WidgetRef ref,
  Event event,
  Group group, {
  bool coaches = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final roster = ref.read(rosterProvider(group.id)).value ?? const [];
  final players = group.hasPlayers
      ? ref.read(playersProvider(group.id)).value ?? const <Player>[]
      : const <Player>[];
  // Admins set a player's answer on a team, or a coach's when coaches
  // RSVP too, and anyone's in a group (SCHED-4, PLAYER-6).
  final isTeam = group.hasPlayers;
  final everyone = eventParticipants(
    roster,
    players,
    isTeam: isTeam,
    links: group.asksCoaches
        ? ref.read(guardianLinksProvider(group.id)).value ?? const []
        : const [],
    coachesRsvp: group.asksCoaches,
  );
  final title = coaches
      ? l10n.eventRsvpForCoach
      : isTeam
      ? l10n.eventRsvpForPlayer
      : l10n.eventSetRsvpFor;
  final picked = await showAdaptiveSheet<Participant>(
    context,
    builder: (context) => ListView(
      shrinkWrap: true,
      children: [
        ListTile(
          title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final p
            in coaches
                ? everyone.coaches
                : [...everyone.main, ...everyone.staff])
          ListTile(
            title: Text(p.shownName),
            onTap: () => Navigator.of(context).pop(p),
          ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return;
  await _setRsvpFor(context, ref, event, group, picked);
}

/// Admins: choose [p]'s answer.
Future<void> _setRsvpFor(
  BuildContext context,
  WidgetRef ref,
  Event event,
  Group group,
  Participant p,
) async {
  final l10n = AppLocalizations.of(context);
  final status = await showAdaptiveSheet<RsvpStatus>(
    context,
    builder: (context) => ListView(
      shrinkWrap: true,
      children: [
        ListTile(
          title: Text(
            l10n.eventRsvpForPerson(p.shownName),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final s in [
          RsvpStatus.going,
          if (group.settings.allowMaybe) RsvpStatus.maybe,
          RsvpStatus.notGoing,
        ])
          ListTile(
            leading: Icon(statusIcon(s), color: statusColor(context, s)),
            title: Text(statusLabel(l10n, s)),
            onTap: () => Navigator.of(context).pop(s),
          ),
      ],
    ),
  );
  if (status == null || !context.mounted) return;
  // Their note stays as it is (#198).
  await setRsvpWithFeedback(
    context,
    ref,
    event,
    RsvpAnswer(participant: p, status: status),
  );
}

/// The optional note on an answer ("Leaving at halftime", SCHED-4, #198):
/// up to [Limits.rsvpNoteMax] characters, with who sees it under the
/// field. Saved empty, the note goes. A note from before #198 can be
/// longer: Save waits until it's short enough.
class _NoteDialog extends StatefulWidget {
  const new({required this.initial});

  final String initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.eventNoteTitle),
      content: TextField(
        controller: _text,
        autofocus: true,
        // A longer one from before #198 is cut to fit at its first edit.
        maxLength: Limits.rsvpNoteMax,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: l10n.eventNoteHint,
          helperText: l10n.eventNoteWho,
          helperMaxLines: 3,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) => FilledButton(
            onPressed: _text.text.trim().length > Limits.rsvpNoteMax
                ? null
                : () => Navigator.of(context).pop(_text.text.trim()),
            child: Text(l10n.save),
          ),
        ),
      ],
    );
  }
}

/// An RSVP row on a card (SPEC §7.3): the name ([label], "Luke" or "You")
/// in a column at least 46 wide, with a coral dot while it's unanswered,
/// then the [pills] (three, or two without Maybe). When the name needs more
/// than 64 px, or a pill would be narrower than 84 px, the name takes its
/// own line above.
class _CardRsvpRow extends StatelessWidget {
  const new({
    required this.label,
    required this.semanticName,
    required this.unanswered,
    required this.pills,
    required this.choice,
  });

  final String? label;
  final String semanticName;
  final bool unanswered;
  final int pills;
  final Widget choice;

  /// The room between a card's buttons, as [RsvpChoice] leaves it.
  static const double _pillGap = 9;

  @override
  Widget build(BuildContext context) {
    final text = label;
    if (text == null) return choice;
    final c = GumdropColors.of(context);
    // "Noah?" in the plain face's Black (Team Shirt, #104), mustard on the
    // dark schemes' answer row and ink on Light's pale one.
    final style = GumdropStyle.of(context).label(
      TextStyle(
        fontSize: 14,
        height: 1.2,
        // The trim's solid color: words never go see-through (#135).
        color: c.brightness == Brightness.dark
            ? c.roles.solidPalette.mustard
            : c.textPrimary,
      ),
    );
    final name = Semantics(
      label: semanticName,
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text('$text?', style: style, maxLines: 1),
          ),
          if (unanswered)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                width: 9,
                height: 9,
                // Your own color: yours to answer, not a warning (#12), in
                // an ink ring so it shows on any panel (#85).
                decoration: BoxDecoration(
                  color: c.you.face,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.ink, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: '$text?', style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final nameWidth = painter.width + 8;
        painter.dispose();
        final column = nameWidth < 46 ? 46.0 : nameWidth;
        // Each pill's width beside the name: the rest of the row, less the
        // gaps between the pills, shared.
        final pill =
            (constraints.maxWidth - column - 4 - _pillGap * (pills - 1)) /
            pills;
        final narrow = column > 64 || pill < 84;
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 20),
                  child: name,
                ),
              ),
              choice,
            ],
          );
        }
        return Row(
          children: [
            SizedBox(width: column, child: name),
            const SizedBox(width: 4),
            Expanded(child: choice),
          ],
        );
      },
    );
  }
}
