// Email problems (ADMIN-14, #39): what a failed email's error reads as in
// plain words, the one line its notification says, and where a tap goes.
import { describe, expect, it } from 'vitest';
import {
  EMAIL_KIND_LABELS,
  emailFailureBody,
  emailProblemsRoute,
  moreEmailFailuresBody,
  plainEmailError,
  type EmailError,
} from '../../src/email/failures.js';

const provider = (code: string, message = ''): EmailError => ({ source: 'provider', code, message });

describe('an error in plain words', () => {
  it("says the day's limit was reached, the provider's or our own", () => {
    const limit = "The day's email limit was reached.";
    expect(plainEmailError(provider('429', '{"name":"daily_quota_exceeded","message":"You have reached your daily email sending quota"}'))).toBe(limit);
    expect(plainEmailError({ source: 'budget', code: '', message: "Today's email budget has no room left for bulk emails." })).toBe(limit);
  });

  it('says to slow down for any other 429', () => {
    expect(plainEmailError(provider('429', '{"name":"rate_limit_exceeded","message":"Too many requests."}'))).toBe(
      'Too many emails at once. The provider asked us to slow down.',
    );
    expect(plainEmailError(provider('429'))).toBe('Too many emails at once. The provider asked us to slow down.');
  });

  it('says the address was rejected only when the error is about the address', () => {
    const rejected = 'The provider rejected this address.';
    expect(plainEmailError(provider('422', '{"name":"validation_error","message":"Invalid `to` field."}'))).toBe(rejected);
    expect(plainEmailError(provider('400', 'The recipient address is not valid'))).toBe(rejected);
    // A 422 about something else isn't blamed on the address.
    expect(plainEmailError(provider('422', '{"message":"The html field is too large."}'))).toBe("The email couldn't be sent.");
  });

  it('says the key was refused for a 401 or a 403', () => {
    const refused = 'The email key was refused. It may be wrong or revoked.';
    expect(plainEmailError(provider('401', 'API key is invalid'))).toBe(refused);
    expect(plainEmailError(provider('403', ''))).toBe(refused);
  });

  it("says when Firebase won't make sign-in links, and what to turn on", () => {
    expect(plainEmailError({ source: 'setupLink', code: 'auth/operation-not-allowed', message: 'OPERATION_NOT_ALLOWED' })).toBe(
      "Firebase won't make sign-in links. Email link sign-in is off in Firebase Authentication.",
    );
    expect(plainEmailError({ source: 'setupLink', code: 'auth/quota-exceeded', message: 'Exceeded daily quota' })).toBe(
      "The email couldn't be sent.",
    );
  });

  it("says when the provider couldn't be reached, and falls back for the rest", () => {
    expect(plainEmailError({ source: 'network', code: '', message: 'TypeError: fetch failed' })).toBe(
      "Couldn't reach the email provider.",
    );
    expect(plainEmailError(provider('500', 'Internal error'))).toBe("The email couldn't be sent.");
  });
});

describe("the notification's line (NOTIF-5)", () => {
  const limit = "The day's email limit was reached.";

  it('names the email, the person, the team and who it was from', () => {
    expect(
      emailFailureBody('setup', 'pat@example.com', { name: 'Pat Lee', teamName: 'Thunder' }, limit),
    ).toBe("Setup email to Pat Lee (pat@example.com) for Thunder failed: the day's email limit was reached.");
    expect(
      emailFailureBody('invite', 'pat@example.com', { teamName: 'Thunder', byName: 'Sam Rivera' }, 'The provider rejected this address.'),
    ).toBe('Invite to pat@example.com for Thunder, from Sam Rivera, failed: the provider rejected this address.');
    expect(
      emailFailureBody('passwordReset', 'pat@example.com', { name: 'Pat Lee' }, "Couldn't reach the email provider."),
    ).toBe("Password reset email to Pat Lee (pat@example.com) failed: couldn't reach the email provider.");
  });

  it("leaves out what isn't known", () => {
    expect(emailFailureBody('securityNotice', 'pat@example.com', {}, "The email couldn't be sent.")).toBe(
      "Security notice to pat@example.com failed: the email couldn't be sent.",
    );
    expect(emailFailureBody('rsvpReminder', 'pat@example.com', { name: '  ', teamName: null, byName: '' }, limit)).toBe(
      "RSVP email to pat@example.com failed: the day's email limit was reached.",
    );
  });

  it("says the error's first sentence, and keeps a name at its start capitalized", () => {
    const firebase = "Firebase won't make sign-in links. Email link sign-in is off in Firebase Authentication.";
    expect(emailFailureBody('setup', 'pat@example.com', { teamName: 'Thunder' }, firebase)).toBe(
      "Setup email to pat@example.com for Thunder failed: Firebase won't make sign-in links.",
    );
    expect(
      emailFailureBody('invite', 'pat@example.com', {}, 'Too many emails at once. The provider asked us to slow down.'),
    ).toBe('Invite to pat@example.com failed: too many emails at once.');
  });

  it('a line too long for a notification gives up who sent it, then the team, then the name, never the reason', () => {
    const limit140 = (line: string) => expect([...line].length).toBeLessThanOrEqual(140);
    const to = 'alexandria.montgomery-fitzgerald@example.com';
    const who = {
      name: 'Alexandria Montgomery-Fitzgerald',
      teamName: 'Riverside Thunder U14 Girls',
      byName: 'Coach Christopher Vandenberg',
    };
    // All of it: 180 characters. Without who sent it and the team, it fits.
    const line = emailFailureBody('setup', to, who, limit);
    expect(line).toBe(`Setup email to Alexandria Montgomery-Fitzgerald (${to}) failed: the day's email limit was reached.`);
    limit140(line);
    // With a short name, only who sent it has to go.
    const noSender = emailFailureBody('setup', 'pat@example.com', { ...who, name: 'Pat Lee' }, limit);
    expect(noSender).toBe("Setup email to Pat Lee (pat@example.com) for Riverside Thunder U14 Girls failed: the day's email limit was reached.");
    // And with a short sender too, nothing does.
    const all = emailFailureBody('setup', 'pat@example.com', { ...who, name: 'Pat Lee', byName: 'Sam Rivera' }, limit);
    expect(all).toBe(
      "Setup email to Pat Lee (pat@example.com) for Riverside Thunder U14 Girls, from Sam Rivera, failed: the day's email limit was reached.",
    );
    limit140(all);
    // The address alone when even the name won't fit.
    const long = `${'a'.repeat(70)}@example.com`;
    expect(emailFailureBody('setup', long, who, limit)).toBe(`Setup email to ${long} failed: the day's email limit was reached.`);
  });

  it('has a name for every kind of email', () => {
    for (const label of Object.values(EMAIL_KIND_LABELS)) expect(label.length).toBeGreaterThan(3);
    expect(Object.keys(EMAIL_KIND_LABELS).sort()).toEqual(
      ['accountSetup', 'addedToTeam', 'invite', 'passwordReset', 'rsvpReminder', 'securityNotice', 'setup', 'superAdminAlert'],
    );
  });

  it('counts the hour for the one that stands for the rest', () => {
    expect(moreEmailFailuresBody(6, limit)).toBe(
      "More emails are failing: 6 in the last hour. Latest: the day's email limit was reached.",
    );
  });
});

describe('where a tap goes', () => {
  it('opens the page at the failure, or the page alone', () => {
    expect(emailProblemsRoute('abc123')).toBe('/admin/email-problems?id=abc123');
    expect(emailProblemsRoute()).toBe('/admin/email-problems');
  });
});
