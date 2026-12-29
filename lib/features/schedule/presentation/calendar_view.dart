import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_buttons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/services/time_zones.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/schedule/application/providers.dart';
import 'package:battleplan/features/schedule/domain/event.dart';
import 'package:battleplan/features/schedule/domain/recurrence.dart';
import 'package:battleplan/features/schedule/presentation/schedule_format.dart';
import 'package:battleplan/features/schedule/presentation/schedule_retry.dart';
import 'package:battleplan/features/schedule/presentation/schedule_screen.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The Calendar view (SCHED-1): a month grid with a dot for each event
/// (in its type's color), and the chosen day's events below it. One
/// team's, or with no [groupId] Your schedule's (SCHED-2).
class CalendarView extends ConsumerStatefulWidget {
  const new({this.groupId, this.onAdd, super.key});

  /// Null is Your schedule: every active team's, each card naming its team.
  final GroupId? groupId;

  /// Adds an event on the day picked (#221); null where I may not add one,
  /// and on Your schedule, which is no one team's to add to.
  final ValueChanged<DateTime>? onAdd;

  @override
  ConsumerState<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ConsumerState<CalendarView> {
  /// The first of the month shown (date-only, UTC). The day picked is
  /// [calendarDayProvider]'s, where the + beside the tabs finds it (#221).
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final zone = ref.watch(viewerTimeZoneProvider).value;
    if (zone == null) return const SkeletonList();
    final now = ZonedTime.wallClock(zone, DateTime.now());
    final today = DateTime.utc(now.year, now.month, now.day);
    final month = _month ?? DateTime.utc(today.year, today.month);
    final team = widget.groupId;
    final selected = ref.watch(calendarDayProvider(team)) ?? today;
    // Today is where it starts, so picking it is picking nothing.
    void pick(DateTime day) => ref
        .read(calendarDayProvider(team).notifier)
        .pick(day == today ? null : day);
    final options = ref.watch(scheduleViewProvider);
    final async = team == null
        ? ref.watch(yourScheduleMonthEventsProvider(month))
        : ref.watch(monthEventsProvider(team, month));
    // A month that failed says so with Try again, rather than an empty
    // calendar nobody can tell from one with nothing on it (#40).
    if (async.hasError && !async.hasValue) {
      return LoadError(onRetry: () => retryMonth(ref, team, month));
    }
    final events = [
      for (final e in async.value ?? const <Event>[])
        if (options.shows(e)) e,
    ];
    final byDay = <DateTime, List<Event>>{};
    for (final e in events) {
      // Multi-day all-day events show on each of their days.
      final first = dayOf(e, zone);
      final last = e.allDay && e.endDate != null
          ? parseDateKey(e.endDate!)
          : first;
      for (var d = first; !d.isAfter(last); d = addDays(d, 1)) {
        (byDay[d] ??= []).add(e);
      }
    }

    // Weeks start on the locale's first day (Sunday in the US).
    final firstWeekday = MaterialLocalizations.of(context)
        .firstDayOfWeekIndex; // 0 = Sunday
    final lead = (month.weekday % 7 - firstWeekday) % 7;
    final gridStart = addDays(month, -lead);
    final nextMonth = DateTime.utc(month.year, month.month + 1);
    final weeks = ((lead + daysBetween(month, nextMonth)) / 7).ceil();
    final dayEvents = byDay[selected] ?? const <Event>[];
    // "My RSVPs" for what the grid shows, from the earliest event in it.
    final window = calendarWindow(zone, month);
    final earliest = events.isEmpty ? null : events.first.startAt;
    final rsvpRange = (
      from: earliest != null && earliest.isBefore(window.from)
          ? earliest
          : window.from,
      until: window.until,
    );

    void go(int months) {
      final first = DateTime.utc(month.year, month.month + months);
      setState(() => _month = first);
      pick(first);
    }

    // Beside the day it's for, or under it when large text or a narrow
    // phone leaves no room on the line.
    final heading = Text(
      dayLabel(l10n, selected),
      style: theme.textTheme.titleSmall,
    );
    final add = widget.onAdd;

    return ListView(
      padding: const EdgeInsets.only(bottom: Space.xxxl * 2)
          .aboveSystemBar(context),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: Row(
            children: [
              IconButton(
                tooltip: l10n.calendarPreviousMonth,
                icon: const Icon(AppIcons.chevronLeft),
                onPressed: () => go(-1),
              ),
              Expanded(
                child: Text(
                  DateFormat.yMMMM(l10n.localeName).format(month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: l10n.calendarNextMonth,
                icon: const Icon(AppIcons.chevronRight),
                onPressed: () => go(1),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: Column(
            children: [
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Text(
                          DateFormat.E(l10n.localeName)
                              .format(addDays(gridStart, i))
                              .characters
                              .first,
                          // The plain face's Black at 12 (#104).
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              for (var w = 0; w < weeks; w++)
                Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: _DayCell(
                          day: addDays(gridStart, w * 7 + i),
                          inMonth:
                              addDays(gridStart, w * 7 + i).month ==
                              month.month,
                          isToday: addDays(gridStart, w * 7 + i) == today,
                          isSelected: addDays(gridStart, w * 7 + i) == selected,
                          events:
                              byDay[addDays(gridStart, w * 7 + i)] ?? const [],
                          onTap: () => pick(addDays(gridStart, w * 7 + i)),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const Divider(height: Space.xl),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: Space.gutter(MediaQuery.sizeOf(context).width),
          ),
          child: add == null
              ? heading
              : Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Space.md,
                  runSpacing: Space.xs,
                  children: [
                    heading,
                    OutlinedButton.icon(
                      style: GumdropButtons.of(context).secondary(
                        height: 44,
                        // Room over and under the words when they're large.
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: Space.xs,
                        ),
                      ),
                      onPressed: () => add(selected),
                      icon: const Icon(AppIcons.add, size: 20),
                      label: Text(
                        l10n.calendarAddOn(shortDate(l10n, selected)),
                      ),
                    ),
                  ],
                ),
        ),
        if (async.isLoading && !async.hasValue)
          const LinearProgressIndicator()
        else if (dayEvents.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Text(
              l10n.scheduleEmptyDay,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final e in dayEvents)
            ScheduleEventRow(
              event: e,
              viewerZone: zone,
              showTeam: team == null,
              openedFrom: team == null ? l10n.yourSchedule : null,
              rsvpRange: rsvpRange,
            ),
      ],
    );
  }
}

/// One day of the month grid: its number and up to three dots.
class _DayCell extends StatelessWidget {
  const new({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.events,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<Event> events;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = GumdropColors.of(context);
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${dayLabel(l10n, day)}, ${l10n.calendarEventCount(events.length)}',
      excludeSemantics: true,
      // The InkWell's own tap is excluded with its semantics.
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(Corners.chip),
        onTap: onTap,
        child: Container(
          // At least 48 tall, taller with large text (SPEC §7.6).
          constraints: const BoxConstraints(minHeight: 48),
          margin: const EdgeInsets.all(1),
          // The picked day on coral with its number and dots in candy ink,
          // as on every candy face; today ringed in the text color.
          decoration: BoxDecoration(
            color: isSelected ? c.you.face : null,
            border: isToday ? Border.all(color: c.textOnPage) : null,
            borderRadius: BorderRadius.circular(Corners.chip),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isSelected
                      ? c.inkOn(c.you)
                      : inMonth
                      ? null
                      : scheme.outline,
                  fontWeight: isToday ? FontWeight.w700 : null,
                ),
              ),
              const SizedBox(height: 2),
              // A dot for each event (SCHED-1), wrapping onto more lines on
              // a busy day.
              Wrap(
                alignment: WrapAlignment.center,
                runSpacing: 2,
                children: [
                  for (final e in events)
                    Container(
                      key: ValueKey('dot-${e.id.value}'),
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      // The type's color on the page (SPEC A.3), so the
                      // types stay apart in every scheme.
                      decoration: BoxDecoration(
                        color: isSelected
                            ? c.inkOn(c.you)
                            : e.isCanceled
                            ? scheme.outline
                            : typeAccent(context, e.type).text,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
