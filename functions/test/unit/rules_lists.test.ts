// Every value list written out by hand in firestore.rules and storage.rules,
// checked against the list the app and the server share (#46).
//
// The rules can't read shared/constants.json, so they spell out their lists:
// the sports, the event types, the RSVP answers, the color schemes, and the
// rest. When a value is added to constants.json (and so to the app, through
// tools/gen_constants.dart) but not to a rules list, the database refuses
// whatever writes it as permission-denied. That was the bug of 2026-11-01,
// when new accounts couldn't edit their profile.
//
// So this test finds every `x in [...]` and every value `hasOnly([...])` in
// both files (not `keys().hasOnly` or `affectedKeys().hasOnly`, which list
// field names), and:
// - each must be in TABLE below, with where its master list is: an enum in
//   constants.json, another list there, the team colors, or a Dart file for
//   the few the server doesn't know (the board variants, the document types,
//   the chat backgrounds). A list someone writes by hand next fails here
//   until it's added;
// - each must hold the same values as its master list, compared as sets, so
//   a value missing from either side fails, naming the rules line;
// - a few lists are a part of their master on purpose (the message types a
//   client may write, the roles that run a team): those must be a subset,
//   and TABLE says why.
// Three checks the search can't find come last: the notification switches
// (a keys().hasOnly), the document kinds (written with ==), and the most
// reminders an event may have.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { CHAT_CANDY_COLORS } from '../../src/admin/inputs.js';
import { RETIRED_TEAM_COLORS, TEAM_COLORS } from '../../src/shared/constants.js';

// The tests run from functions/, so the files they read are named '../...',
// which is how ci_changes.test.ts finds them, to check that a change to one
// still runs this test in CI (tools/ci_changes.sh).
const read = (path: string) => readFileSync(resolve(process.cwd(), path), 'utf8');

type RulesFile = 'firestore.rules' | 'storage.rules';
const RULES: Record<RulesFile, string> = {
  'firestore.rules': read('../firestore.rules'),
  'storage.rules': read('../storage.rules'),
};
const PLAY_DART = '../lib/features/plays/domain/play.dart';
const GROUP_DART = '../lib/features/groups/domain/group.dart';
const DOCUMENT_DART = '../lib/features/documents/domain/document.dart';

const constants = JSON.parse(read('../shared/constants.json')) as {
  enums: Record<string, string[]>;
  reminderOffsetsMinutes: number[];
  notGoingAlertHours: number[];
  pesterDays: number[];
  pesterHours: number[];
  photoContentTypes: string[];
  limits: Record<string, number>;
  specialSchemes: { schemes: string[] };
};
const enums = constants.enums;
/** The master list of an enum in constants.json, failing loudly if it's gone. */
const en = (name: string): string[] => {
  const values = enums[name];
  if (!values) throw new Error(`shared/constants.json has no enum ${name}`);
  return values;
};

// ---- The app's own lists the server doesn't know ----

/** The values of a Dart enum whose members carry their stored string, `full('full')`. */
function dartStoredEnum(path: string, name: string): string[] {
  const src = read(path);
  const start = src.indexOf(`enum ${name} {`);
  if (start < 0) throw new Error(`${path} has no enum ${name}`);
  const body = src.slice(start, src.indexOf(';', start));
  return [...body.matchAll(/\b\w+\('([^']+)'\)/g)].map((m) => m[1]);
}

/** The names of a plain Dart enum, `enum ChatBackground { plain, pattern, photo }`. */
function dartPlainEnum(path: string, name: string): string[] {
  const m = read(path).match(new RegExp(`enum ${name} \\{([^}]*)\\}`));
  if (!m) throw new Error(`${path} has no enum ${name}`);
  return m[1].split(',').map((s) => s.trim()).filter(Boolean);
}

/** The document types people may upload that aren't images (DOC-2): the
 *  rules take the photo types by isPhoto (#131) and list the rest. */
function documentTypes(): string[] {
  const src = read(DOCUMENT_DART);
  const start = src.indexOf('const Map<String, String> documentContentTypes = {');
  if (start < 0) throw new Error('document.dart has no documentContentTypes');
  const body = src.slice(start, src.indexOf('};', start));
  const types = [...body.matchAll(/:\s*'([^']+)'/g)].map((m) => m[1]);
  return [...new Set(types.filter((t) => !t.startsWith('image/')))];
}

/** What the rules accept as a team color: the palette and the retired colors (TEAM-5). */
const teamColors = [...TEAM_COLORS, ...Object.keys(RETIRED_TEAM_COLORS)];

// ---- The table: every list the rules write by hand ----

interface Entry {
  file: RulesFile;
  /** What the list is tested against, as the rules write it. */
  subject: string;
  /** How many times the rules write this list (the color schemes, three). */
  count?: number;
  /** Where the master list is, for the failure message. */
  from: string;
  values: () => (string | number)[];
  /** A part of the master list on purpose, and why: then a subset. */
  part?: string;
}

const F: RulesFile = 'firestore.rules';
const S: RulesFile = 'storage.rules';

/**
 * The color schemes someone may pick or set as a default (SET-2): all of
 * enums.teamScheme but the special edition ones (#200), which only a super
 * admin puts on a team, through Functions. So a special edition scheme in
 * one of the rules' lists fails here, as one missing from them would.
 */
const pickableSchemes = (): string[] => en('teamScheme').filter((s) => !constants.specialSchemes.schemes.includes(s));

const TABLE: Entry[] = [
  // Who's an admin of a team: the owner and the admins, a part of the roles on purpose.
  { file: F, subject: 'member(g).role', from: 'enums.memberRole', values: () => en('memberRole'),
    part: 'only the owner and the admins run a team; members and the rest do not' },
  // The same for @everyone, without isAdmin's cost (mentionsOk).
  { file: F, subject: 'member(m.groupId).role', from: 'enums.memberRole', values: () => en('memberRole'),
    part: 'only the owner and the admins run a team; members and the rest do not' },
  { file: S, subject: 'data.role', from: 'enums.memberRole', values: () => en('memberRole'),
    part: 'only the owner and the admins run a team; members and the rest do not' },

  // The account (users/{uid}).
  { file: F, subject: 'p.themeMode', from: 'enums.themePreference', values: () => en('themePreference') },
  { file: F, subject: 'p.colorScheme', from: 'enums.teamScheme but specialSchemes', values: pickableSchemes },
  { file: F, subject: 'p.avatarColor', from: 'enums.avatarColor', values: () => en('avatarColor') },
  { file: F, subject: 'd.platform', from: 'enums.devicePlatform', values: () => en('devicePlatform') },
  // The app they last opened (#169).
  { file: F, subject: 'a.platform', from: 'enums.devicePlatform', values: () => en('devicePlatform') },

  // The team: its default scheme, where new members' notifications start,
  // its chat look, its sport and its color.
  { file: F, subject: 'incoming().colorScheme', count: 2, from: 'enums.teamScheme but specialSchemes', values: pickableSchemes },
  { file: F, subject: "incoming().get('newMemberNotificationLevel', 'all')", from: 'enums.notificationLevel',
    values: () => en('notificationLevel') },
  // How close to an event a player's Can't go tells the coaches (#197).
  { file: F, subject: "incoming().get('notGoingAlertHours', 24)", from: 'notGoingAlertHours',
    values: () => constants.notGoingAlertHours },
  // Pester mode's days and hours (#202).
  { file: F, subject: "incoming().get('pesterDays', 3)", from: 'pesterDays', values: () => constants.pesterDays },
  { file: F, subject: "incoming().get('pesterHours', 3)", from: 'pesterHours', values: () => constants.pesterHours },
  { file: F, subject: 't.bubbleColor', from: 'TEAM_COLORS, RETIRED_TEAM_COLORS and CHAT_CANDY_COLORS',
    values: () => [...teamColors, ...CHAT_CANDY_COLORS] },
  { file: F, subject: "t.get('background', 'plain')", from: 'ChatBackground in lib/features/groups/domain/group.dart',
    values: () => dartPlainEnum(GROUP_DART, 'ChatBackground') },
  { file: F, subject: 't.sport', from: 'enums.sport', values: () => en('sport') },
  { file: F, subject: 't.color', from: 'TEAM_COLORS and RETIRED_TEAM_COLORS', values: () => teamColors },

  // A member: their team bell and their answer to "Who are you here for?".
  { file: F, subject: 'incoming().notificationLevel', from: 'enums.notificationLevel', values: () => en('notificationLevel') },
  { file: F, subject: 'incoming().hereFor', from: 'enums.hereFor', values: () => en('hereFor') },

  // Messages: reactions, and the types a client may write, a part of the
  // types on purpose (event and system messages are the server's).
  { file: F, subject: 'request.resource.data.reactions[uid()]', from: 'enums.reaction', values: () => en('reaction') },
  { file: F, subject: 'resource.data.type', from: 'enums.messageType', values: () => en('messageType'),
    part: 'only text and photo messages can be edited; event and system messages are written by the server' },
  { file: F, subject: 'm.type', count: 4, from: 'enums.messageType', values: () => en('messageType'),
    part: 'a client writes text, photo and poll messages; event and system messages are written by the server' },

  // A poll vote: the option ids, "0" to one less than the most options.
  { file: F, subject: 'v.optionIds', from: 'limits.pollOptionsMax',
    values: () => Array.from({ length: constants.limits.pollOptionsMax }, (_, i) => String(i)) },

  // Events, RSVPs and assignments.
  { file: F, subject: 'e.type', from: 'enums.eventType', values: () => en('eventType') },
  { file: F, subject: 'e.reminderOffsets', from: 'reminderOffsetsMinutes', values: () => constants.reminderOffsetsMinutes },
  { file: F, subject: 'homeAway', from: 'enums.homeAway', values: () => en('homeAway') },
  { file: F, subject: 'r.participantType', from: 'enums.participantType', values: () => en('participantType') },
  // A note on an answer (#198) takes the answer's participant types.
  { file: F, subject: 'n.participantType', from: 'enums.participantType', values: () => en('participantType') },
  { file: F, subject: 'r.status', from: 'enums.rsvpStatus', values: () => en('rsvpStatus') },
  { file: F, subject: 'a.kind', from: 'enums.assignmentKind', values: () => en('assignmentKind') },

  // Dues, plays and documents.
  { file: F, subject: 'c.status', from: 'enums.dueStatus', values: () => en('dueStatus') },
  { file: F, subject: 'p.board', from: 'enums.playBoard', values: () => en('playBoard') },
  { file: F, subject: 'p.variant', from: 'BoardVariant in lib/features/plays/domain/play.dart',
    values: () => dartStoredEnum(PLAY_DART, 'BoardVariant') },
  { file: F, subject: 'd.contentType', from: 'documentContentTypes in lib/features/documents/domain/document.dart',
    values: documentTypes },
  { file: S, subject: 'request.resource.contentType', from: 'documentContentTypes in lib/features/documents/domain/document.dart',
    values: documentTypes },
  // The photo types uploads take (#131): never every image/*, since an SVG
  // can carry its own script.
  { file: F, subject: 'photoType', from: 'photoContentTypes', values: () => constants.photoContentTypes },
  { file: S, subject: 'photoType', from: 'photoContentTypes', values: () => constants.photoContentTypes },

  // The team ledger (#182): a treasurer's level, as each rules file reads
  // it, and a line's direction, category, and method. A receipt's type is
  // storage.rules' to check, on the upload.
  { file: F, subject: 'ledgerLevel(g)', from: 'enums.ledgerLevel', values: () => en('ledgerLevel') },
  { file: S, subject: 'ledgerAccess(g)', from: 'enums.ledgerLevel', values: () => en('ledgerLevel') },
  { file: F, subject: 'e.direction', from: 'enums.ledgerDirection', values: () => en('ledgerDirection') },
  { file: F, subject: 'e.category', from: 'enums.ledgerCategory', values: () => en('ledgerCategory') },
  { file: F, subject: 'e.method', from: 'enums.ledgerMethod', values: () => en('ledgerMethod') },

  // A team's plan, as hasPester reads it to find its entry in
  // config/app.plans (#205): Pro and Premium, anything else being Free.
  { file: F, subject: 'raw', from: 'enums.teamPlan', values: () => en('teamPlan'),
    part: "Free is what's left: absent, 'free' or anything else" },
];

// ---- Finding the lists ----

interface Found {
  file: RulesFile;
  line: number;
  subject: string;
  values: (string | number)[];
}

/** What a list is tested against: the expression just before ` in [` or
 *  `.hasOnly([`, as written (`p.themeMode`, `incoming().get('x', 'y')`,
 *  `request.resource.data.reactions[uid()]`). */
const subjectRe = /([A-Za-z_]\w*(?:\([^()]*\))?(?:\.[A-Za-z_]\w*(?:\([^()]*\))?)*(?:\[[^\]]*\])?)\s*$/;

/** The values between the brackets that open at [open], as strings and numbers. */
function listValues(src: string, open: number): (string | number)[] {
  const close = src.indexOf(']', open);
  const body = src.slice(open + 1, close);
  return [...body.matchAll(/'([^']*)'|(-?\d+(?:\.\d+)?)/g)].map((m) => (m[1] !== undefined ? m[1] : Number(m[2])));
}

/** A rules file with its comments blanked out, since a comment can quote a
 *  list, keeping every character where it was so line numbers still match.
 *  A `//` inside a string (a URL pattern) is not a comment. */
function rulesCode(file: RulesFile): string {
  const src = RULES[file];
  let out = '';
  let quote = '';
  for (let i = 0; i < src.length; i++) {
    const c = src[i];
    if (quote) {
      if (c === '\\') {
        out += c + (src[i + 1] ?? '');
        i++;
        continue;
      }
      if (c === quote) quote = '';
      out += c;
    } else if (c === "'" || c === '"') {
      quote = c;
      out += c;
    } else if (c === '/' && src[i + 1] === '/') {
      const end = src.indexOf('\n', i);
      const stop = end < 0 ? src.length : end;
      out += ' '.repeat(stop - i);
      i = stop - 1;
    } else {
      out += c;
    }
  }
  return out;
}

/** The text of a rules function, from `function name(` to the next function. */
function rulesFunction(file: RulesFile, name: string): string {
  const src = rulesCode(file);
  const start = src.indexOf(`function ${name}(`);
  if (start < 0) throw new Error(`${file} has no function ${name}`);
  const next = src.indexOf('function ', start + 'function '.length);
  return src.slice(start, next < 0 ? undefined : next);
}

function findLists(file: RulesFile): Found[] {
  const src = rulesCode(file);
  const found: Found[] = [];
  for (const m of src.matchAll(/\s+in\s+\[|\.hasOnly\(\[/g)) {
    const before = src.slice(0, m.index);
    const subject = before.match(subjectRe)?.[1];
    if (!subject) throw new Error(`${file}: a list with nothing before it at offset ${m.index}`);
    // keys().hasOnly and affectedKeys().hasOnly list field names, not values.
    if (m[0].startsWith('.hasOnly') && /(?:^|\.)(?:keys|affectedKeys)\(\)$/.test(subject)) continue;
    const open = m.index! + m[0].length - 1;
    found.push({ file, line: before.split('\n').length, subject, values: listValues(src, open) });
  }
  return found;
}

const allFound = [...findLists('firestore.rules'), ...findLists('storage.rules')];
const where = (f: Found) => `${f.file}:${f.line} (${f.subject})`;
const sameSubject = (e: Entry, f: Found) => e.file === f.file && e.subject === f.subject;

describe("the rules' value lists keep up with the app's (#46)", () => {
  it('finds the lists', () => {
    // A sanity check on the search itself: there are about thirty.
    expect(allFound.length).toBeGreaterThan(25);
  });

  it('knows every list the rules write by hand', () => {
    const unknown = allFound.filter((f) => !TABLE.some((e) => sameSubject(e, f))).map(where);
    expect(unknown, 'a list in the rules that rules_lists.test.ts does not know: add it to TABLE with its master list').toEqual([]);
    for (const e of TABLE) {
      const n = allFound.filter((f) => sameSubject(e, f)).length;
      expect(n, `${e.file}: ${e.subject} should be written ${e.count ?? 1} time(s), found ${n}`).toBe(e.count ?? 1);
    }
  });

  for (const e of TABLE) {
    it(`${e.file}: ${e.subject} ${e.part ? 'is a part of' : 'matches'} ${e.from}`, () => {
      const master = e.values();
      expect(master.length, `${e.from} is empty`).toBeGreaterThan(0);
      for (const f of allFound.filter((x) => sameSubject(e, x))) {
        const notInMaster = f.values.filter((v) => !master.includes(v));
        expect(notInMaster, `${where(f)} has values ${e.from} doesn't`).toEqual([]);
        expect(new Set(f.values).size, `${where(f)} lists a value twice`).toBe(f.values.length);
        if (!e.part) {
          const missing = master.filter((v) => !f.values.includes(v));
          expect(missing, `${where(f)} is missing values from ${e.from}`).toEqual([]);
        }
      }
    });
  }

  // ---- The checks the search can't find ----

  it("validPrefs lists every notification switch, plus the old 'events' (a keys().hasOnly)", () => {
    const m = rulesFunction(F, 'validPrefs').match(/\.keys\(\)\.hasOnly\(\[([^\]]*)\]/);
    expect(m, 'validPrefs has no keys().hasOnly list').not.toBeNull();
    const keys = [...m![1].matchAll(/'([^']+)'/g)].map((q) => q[1]).sort();
    // 'events' was one switch before the event kinds had their own (NOTIF-3);
    // an old account may still hold it.
    expect(keys).toEqual([...en('notificationPref'), 'events'].sort());
  });

  it('a document is a file or a link, the document kinds (written with ==)', () => {
    const kinds = [...rulesFunction(F, 'validDocument').matchAll(/d\.kind == '([^']+)'/g)].map((m) => m[1]).sort();
    expect(kinds).toEqual([...en('documentKind')].sort());
  });

  it('an event has at most limits.eventRemindersMax reminders', () => {
    const m = rulesCode(F).match(/e\.reminderOffsets\.size\(\) <= (\d+)/);
    expect(m, "the rules no longer cap an event's reminders").not.toBeNull();
    expect(Number(m![1])).toBe(constants.limits.eventRemindersMax);
  });
});
