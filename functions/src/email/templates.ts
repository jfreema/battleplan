// The emails BattlePlan sends from Functions (ARCH §6.7).
import { escapeHtml, layout, type Email } from './service.js';

/** AUTH-6: an admin added someone who has no account yet. */
export function setupEmail(to: string, teamName: string, addedBy: string, link: string): Email {
  return {
    to,
    subject: `${addedBy} added you to ${teamName} on BattlePlan`,
    ...layout(
      [
        `${addedBy} added you to ${teamName} on BattlePlan, the app your team uses for chat, schedules, and RSVPs.`,
        'Tap the button to set up your account. You can sign in with Google, Apple, or a password after that. The link works once and expires soon; ask your team admin for a new one if it does.',
      ],
      { label: 'Set up my account', url: link },
    ),
  };
}

/** ADMIN-4: a super admin set up an account for someone, without a team. */
export function accountSetupEmail(to: string, addedBy: string, link: string): Email {
  return {
    to,
    subject: `${addedBy} set up a BattlePlan account for you`,
    ...layout(
      [
        `${addedBy} set up a BattlePlan account for you. BattlePlan is the app teams use for chat, schedules, and RSVPs.`,
        'Tap the button to finish setting it up. You can sign in with Google, Apple, or a password after that. The link works once and expires soon.',
      ],
      { label: 'Set up my account', url: link },
    ),
  };
}

/**
 * ADMIN-4, AUTH-6: a super admin sent a password reset. The link lets the
 * person choose a new password themselves; nobody else ever sees or sets it.
 */
export function passwordResetEmail(to: string, link: string): Email {
  return {
    to,
    subject: 'Reset your BattlePlan password',
    ...layout(
      [
        'BattlePlan support sent you a link to choose a new password.',
        "If you sign in with Google or Apple, you don't need a password. If you didn't ask for this, you can ignore this email.",
      ],
      { label: 'Choose a new password', url: link },
    ),
  };
}

/** TEAM-7: someone with an account was added to a team. */
export function addedToTeamEmail(to: string, teamName: string, addedBy: string, url: string): Email {
  return {
    to,
    subject: `You're on ${teamName} on BattlePlan`,
    ...layout([`${addedBy} added you to ${teamName}.`], { label: `Open ${teamName}`, url }),
  };
}

/** INV-4: an email invite with a single-use link. */
export function inviteEmail(to: string, teamName: string, invitedBy: string, url: string, note?: string): Email {
  return {
    to,
    subject: `${invitedBy} invited you to join ${teamName} on BattlePlan`,
    ...layout(
      [
        `${invitedBy} invited you to join ${teamName} on BattlePlan.`,
        ...(note ? [`"${note}"`] : []),
        'This link works once and expires in 14 days.',
      ],
      { label: `Join ${teamName}`, url },
    ),
  };
}

/** AUTH-7: a sign-in method was added or removed. */
export function securityNoticeEmail(to: string, change: string): Email {
  return {
    to,
    subject: 'A change to how you sign in to BattlePlan',
    ...layout([change, "If this wasn't you, contact support@getbattleplan.app right away."]),
  };
}

/**
 * SAFE-4: someone filed a report, for every super admin. It names the team,
 * what was reported, and why, but never who reported it or what was said.
 */
export function reportAlertEmail(
  to: string,
  report: { teamName: string; what: string; reason: string; teamVisible: boolean; direct?: boolean },
  url: string,
): Email {
  // A direct conversation (CHAT-19) has no team or admins: only super admins act.
  if (report.direct) {
    return {
      to,
      subject: `New report in a direct message: ${report.what}`,
      ...layout(
        [
          `Someone reported ${report.what} in a direct message (${report.reason}).`,
          'Direct messages have no team admins, so only super admins see it.',
          'BattlePlan promises to act on every report within 24 hours.',
        ],
        { label: 'Open reports', url },
      ),
    };
  }
  return {
    to,
    subject: `New report on ${report.teamName}: ${report.what}`,
    ...layout(
      [
        `Someone on ${report.teamName} reported ${report.what} (${report.reason}).`,
        report.teamVisible
          ? "The team's admins can act on it too."
          : "It's about one of the team's admins, so only super admins see it.",
        'BattlePlan promises to act on every report within 24 hours.',
      ],
      { label: 'Open reports', url },
    ),
  };
}

/** SAFE-4: the daily reminder of reports still open after 12 hours. */
export function openReportsEmail(to: string, count: number, oldestHours: number, url: string): Email {
  const reports = count === 1 ? '1 report is' : `${count} reports are`;
  return {
    to,
    subject: `${reports} waiting on BattlePlan`,
    ...layout(
      [
        `${reports} still open; the oldest was filed ${oldestHours} hours ago.`,
        'BattlePlan promises to act on every report within 24 hours.',
      ],
      { label: 'Open reports', url },
    ),
  };
}

/** "a soccer team", "an other team" never: just "a team". */
function aTeam(sport: string): string {
  if (!sport || sport === 'other') return 'a team';
  return `${/^[aeiou]/i.test(sport) ? 'an' : 'a'} ${sport} team`;
}

/**
 * ADMIN-9: someone finished signing up, for every super admin. A likely
 * Google Play test account (#52) says so in its subject and first line, so
 * it isn't mistaken for a bot.
 */
export function newAccountEmail(
  to: string,
  account: { name: string; email: string; methods: string[]; addedByAdmin: boolean; playTest?: boolean },
  url: string,
): Email {
  const how = account.methods.length ? `, with ${account.methods.join(' and ')}` : '';
  return {
    to,
    subject: account.playTest
      ? `New account (likely Google Play test): ${account.name}`
      : `New account: ${account.name}`,
    ...layout(
      [
        ...(account.playTest
          ? [
              "This looks like one of Google Play's test accounts, from its automatic checks after an Android " +
                'upload. Nothing needs doing.',
            ]
          : []),
        `${account.name} (${account.email}) finished signing up for BattlePlan${how}.`,
        ...(account.addedByAdmin ? ['A team admin added them first.'] : []),
      ],
      { label: 'Open in the Super Admin Panel', url },
    ),
  };
}

/** How many sign-ups a spike email names before "and 7 more". */
export const SPIKE_NAMES_SHOWN = 20;

/**
 * ADMIN-9 (#52): sign-ups spiked, for every super admin: how many in the
 * last hour, who (the newest [SPIKE_NAMES_SHOWN], then "and 7 more"), and
 * what to do if they look like bots.
 */
export function signupSpikeEmail(
  to: string,
  spike: { count: number; people: { name: string; email: string }[] },
  url: string,
): Email {
  const shown = spike.people.slice(0, SPIKE_NAMES_SHOWN).map((a) => (a.email ? `${a.name} (${a.email})` : a.name));
  const more = spike.count - shown.length;
  return {
    to,
    subject: `Sign-up spike: ${spike.count} new accounts in the last hour`,
    ...layout(
      [
        `${spike.count} new accounts finished signing up for BattlePlan in the last hour:`,
        ...shown,
        ...(more > 0 ? [`and ${more} more`] : []),
        "If these look like bots, you can disable them on the Users page. Google Play test accounts aren't counted.",
      ],
      { label: 'Open Users', url },
    ),
  };
}

/** ADMIN-9: someone created a team or a basic group (TEAM-14), for every super admin. */
export function teamCreatedEmail(
  to: string,
  team: { name: string; kind?: string; sport: string; ownerName: string; ownerEmail: string },
  url: string,
): Email {
  const owner = team.ownerEmail ? `${team.ownerName} (${team.ownerEmail})` : team.ownerName;
  const group = team.kind === 'group';
  return {
    to,
    subject: `${group ? 'New group' : 'New team'}: ${team.name}`,
    ...layout([`${owner} created ${team.name}, ${group ? 'a group' : aTeam(team.sport)}.`], {
      label: 'Open in the Super Admin Panel',
      url,
    }),
  };
}

/** ADMIN-9: a team was deleted, for every super admin. */
export function teamDeletedEmail(
  to: string,
  team: { name: string; memberCount: number; actorName: string; bySuperAdmin: boolean },
  url: string,
): Email {
  const members = team.memberCount === 1 ? '1 member' : `${team.memberCount} members`;
  const who = team.bySuperAdmin ? `${team.actorName}, a super admin,` : team.actorName;
  return {
    to,
    subject: `Team deleted: ${team.name}`,
    ...layout([`${who} deleted ${team.name}, which had ${members}. Everything in it is gone.`], {
      label: 'Open the audit log',
      url,
    }),
  };
}

/**
 * ADMIN-2, ADMIN-9: one email for teams a super admin deleted together from
 * the panel's list, in place of one email per team, so a bulk delete of fifty
 * teams doesn't spend fifty of the day's emails. It lists each team with how
 * many members it had.
 */
export function teamsDeletedEmail(
  to: string,
  input: { teams: { name: string; memberCount: number }[]; actorName: string },
  url: string,
): Email {
  const count = input.teams.length;
  const teams = count === 1 ? '1 team' : `${count} teams`;
  const lines = input.teams.map((t) => {
    const members = t.memberCount === 1 ? '1 member' : `${t.memberCount} members`;
    return `${t.name} (${members})`;
  });
  return {
    to,
    subject: `${count === 1 ? 'Team' : 'Teams'} deleted: ${teams}`,
    ...layout(
      [`${input.actorName}, a super admin, deleted ${teams} at once. Everything in them is gone.`, ...lines],
      { label: 'Open the audit log', url },
    ),
  };
}

/** Readable names for sign-in methods. */
export function methodName(id: string): string {
  return ({ 'google.com': 'Google', 'apple.com': 'Apple', password: 'Password' } as Record<string, string>)[id] ?? id;
}


/** One player an RSVP email asks about, with a link for each answer. */
export interface RsvpAsk {
  /** "Is Emma going?", or "Are you going?" for one's own player. */
  question: string;
  going: string;
  /** Null when the team doesn't allow Maybe. */
  maybe: string | null;
  notGoing: string;
}

/**
 * SCHED-14: an admin's "Email people who haven't RSVP'd": the event, then
 * each player it asks about on their own (PLAYER-11), with an answer link
 * for each answer.
 */
export function rsvpReminderEmail(input: {
  to: string;
  team: string;
  title: string;
  when: string;
  place: string;
  asks: RsvpAsk[];
  sentBy: string;
  /** The event in BattlePlan. */
  eventUrl: string;
}): Email {
  const answersOf = (ask: RsvpAsk): [string, string, boolean][] => [
    ['Going', ask.going, true],
    ...(ask.maybe ? [['Maybe', ask.maybe, false] as [string, string, boolean]] : []),
    ["Can't go", ask.notGoing, false],
  ];
  const by = `${input.sentBy || 'Your coach'} sent this to everyone who hasn't RSVP'd.`;
  const text = [
    input.team,
    [input.title, input.when, input.place].filter(Boolean).join('\n'),
    ...input.asks.flatMap((ask) => [ask.question, answersOf(ask).map(([label, url]) => `${label}: ${url}`).join('\n')]),
    `${by} You can also answer in BattlePlan: ${input.eventUrl}`,
    '— BattlePlan',
  ].join('\n\n');
  const button = (label: string, url: string, primary: boolean) =>
    `<a href="${escapeHtml(url)}" style="display:inline-block;margin:0 8px 8px 0;padding:12px 20px;border-radius:999px;` +
    `text-decoration:none;font-weight:600;${primary ? 'background:#2F5BEA;color:#fff' : 'border:2px solid #2F5BEA;color:#2F5BEA'}">` +
    `${escapeHtml(label)}</a>`;
  const html =
    '<div style="font-family:-apple-system,Segoe UI,Roboto,sans-serif;font-size:16px;line-height:1.5;color:#1a1c22;max-width:520px">' +
    `<p style="margin:0;color:#5b5f6b;font-size:14px">${escapeHtml(input.team)}</p>` +
    `<p style="margin:4px 0 0;font-size:22px;font-weight:700">${escapeHtml(input.title)}</p>` +
    `<p style="margin:4px 0 16px">${[input.when, input.place].filter(Boolean).map(escapeHtml).join('<br>')}</p>` +
    input.asks
      .map(
        (ask) =>
          `<p style="font-weight:600">${escapeHtml(ask.question)}</p>` +
          `<p>${answersOf(ask).map(([label, url, primary]) => button(label, url, primary)).join('')}</p>`,
      )
      .join('') +
    `<p style="color:#5b5f6b;font-size:14px">${escapeHtml(by)} You can also <a href="${escapeHtml(input.eventUrl)}" style="color:#2549c4">answer in BattlePlan</a>.</p>` +
    '<p style="color:#5b5f6b;font-size:14px">— BattlePlan</p></div>';
  return { to: input.to, subject: `${input.team}: RSVP for ${input.title}, ${input.when}`, text, html };
}

/** One event a Pester mode email asks about (#202), with each player it asks about. */
export interface PesterEvent {
  title: string;
  when: string;
  place: string;
  asks: RsvpAsk[];
  /** The event in BattlePlan. */
  eventUrl: string;
}

/**
 * Pester mode's email (#202): every event of one team that the person
 * hasn't answered for and that the hour's run reminded them of, daily or
 * hourly (#207), soonest first, each with its players asked on their own
 * and an answer link for each answer, as [rsvpReminderEmail] has them. One
 * email an hour at most for a team, however many events it names. It says
 * how to stop them: answer, or turn the team's notifications off, which
 * these emails follow.
 */
export function pesterEmail(input: { to: string; team: string; events: PesterEvent[] }): Email {
  const answersOf = (ask: RsvpAsk): [string, string, boolean][] => [
    ['Going', ask.going, true],
    ...(ask.maybe ? [['Maybe', ask.maybe, false] as [string, string, boolean]] : []),
    ["Can't go", ask.notGoing, false],
  ];
  const why =
    `${input.team} keeps reminding everyone who hasn't RSVP'd as an event gets close. Answer and these stop. ` +
    "To stop them without answering, turn off the team's notifications in BattlePlan.";
  const text = [
    input.team,
    ...input.events.flatMap((e) => [
      [e.title, e.when, e.place].filter(Boolean).join('\n'),
      ...e.asks.flatMap((ask) => [ask.question, answersOf(ask).map(([label, url]) => `${label}: ${url}`).join('\n')]),
      `Open it in BattlePlan: ${e.eventUrl}`,
    ]),
    why,
    '— BattlePlan',
  ].join('\n\n');
  const button = (label: string, url: string, primary: boolean) =>
    `<a href="${escapeHtml(url)}" style="display:inline-block;margin:0 8px 8px 0;padding:12px 20px;border-radius:999px;` +
    `text-decoration:none;font-weight:600;${primary ? 'background:#2F5BEA;color:#fff' : 'border:2px solid #2F5BEA;color:#2F5BEA'}">` +
    `${escapeHtml(label)}</a>`;
  const html =
    '<div style="font-family:-apple-system,Segoe UI,Roboto,sans-serif;font-size:16px;line-height:1.5;color:#1a1c22;max-width:520px">' +
    `<p style="margin:0;color:#5b5f6b;font-size:14px">${escapeHtml(input.team)}</p>` +
    input.events
      .map(
        (e) =>
          `<p style="margin:16px 0 0;font-size:22px;font-weight:700">${escapeHtml(e.title)}</p>` +
          `<p style="margin:4px 0 16px">${[e.when, e.place].filter(Boolean).map(escapeHtml).join('<br>')}</p>` +
          e.asks
            .map(
              (ask) =>
                `<p style="font-weight:600">${escapeHtml(ask.question)}</p>` +
                `<p>${answersOf(ask).map(([label, url, primary]) => button(label, url, primary)).join('')}</p>`,
            )
            .join('') +
          `<p style="font-size:14px"><a href="${escapeHtml(e.eventUrl)}" style="color:#2549c4">Open it in BattlePlan</a></p>`,
      )
      .join('') +
    `<p style="color:#5b5f6b;font-size:14px">${escapeHtml(why)}</p>` +
    '<p style="color:#5b5f6b;font-size:14px">— BattlePlan</p></div>';
  const first = input.events[0];
  const subject =
    input.events.length === 1
      ? `${input.team}: RSVP for ${first.title}, ${first.when}`
      : `${input.team}: ${input.events.length} events need your RSVP`;
  return { to: input.to, subject, text, html };
}
