// GENERATED from shared/constants.json by tools/gen_constants.dart. Do not edit.
// ignore_for_file: public_member_api_docs, constant_identifier_names

const String idSeparator = '_';
const String inviteCodeAlphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

/// Firestore collection names.
abstract final class Collections {
  static const String users = 'users';
  static const String devices = 'devices';
  static const String userBlocks = 'userBlocks';
  static const String groups = 'groups';
  static const String groupMembers = 'groupMembers';
  static const String memberContacts = 'memberContacts';
  static const String leftReadOnly = 'leftReadOnly';
  static const String players = 'players';
  static const String playerGuardians = 'playerGuardians';
  static const String playerDetails = 'playerDetails';
  static const String guardianRequests = 'guardianRequests';
  static const String invites = 'invites';
  static const String messages = 'messages';
  static const String polls = 'polls';
  static const String pollVotes = 'pollVotes';
  static const String pollPlayerVotes = 'pollPlayerVotes';
  static const String eventSeries = 'eventSeries';
  static const String events = 'events';
  static const String rsvps = 'rsvps';
  static const String rsvpNotes = 'rsvpNotes';
  static const String eventPlans = 'eventPlans';
  static const String groupDocuments = 'groupDocuments';
  static const String notifications = 'notifications';
  static const String reports = 'reports';
  static const String auditLogs = 'auditLogs';
  static const String rateLimits = 'rateLimits';
  static const String config = 'config';
  static const String notifyLog = 'notifyLog';
  static const String notifyRetries = 'notifyRetries';
  static const String heldNotices = 'heldNotices';
  static const String plays = 'plays';
  static const String playShares = 'playShares';
  static const String calendarLinks = 'calendarLinks';
  static const String teamCalendars = 'teamCalendars';
  static const String answerLinks = 'answerLinks';
  static const String assignments = 'assignments';
  static const String dues = 'dues';
  static const String dueCharges = 'dueCharges';
  static const String duesPayments = 'duesPayments';
  static const String duesAdmins = 'duesAdmins';
  static const String ledgerEntries = 'ledgerEntries';
  static const String ledgerAccess = 'ledgerAccess';
  static const String ledgerSummaries = 'ledgerSummaries';
  static const String ops = 'ops';
  static const String emailFailures = 'emailFailures';
  static const String teamTags = 'teamTags';
  static const String userTags = 'userTags';
}

/// Limits shared with the server and security rules.
abstract final class Limits {
  static const int campCustomColorSlots = 12;
  static const int campOpacityMinPercent = 50;
  static const int messageTextMax = 4000;
  static const int messageAttachmentsMax = 10;
  static const int messagePageSize = 50;
  static const int messageMinIntervalMs = 1000;
  static const int mentionsMax = 20;
  static const int searchWordsMax = 100;
  static const int searchWordLengthMax = 30;
  static const int searchPageSize = 20;
  static const int pollQuestionMax = 200;
  static const int pollOptionsMin = 2;
  static const int pollOptionsMax = 10;
  static const int pollOptionTextMax = 80;
  static const int eventRemindersMax = 6;
  static const int eventTitleMax = 100;
  static const int eventNotesMax = 2000;
  static const int eventCancelNoteMax = 200;
  static const int eventWebsiteMax = 500;
  static const int locationNameMax = 100;
  static const int locationAddressMax = 200;
  static const int locationNoteMax = 100;
  static const int placeIdMax = 300;
  static const int opponentMax = 60;
  static const int arriveMinutesMax = 240;
  static const int rsvpNoteMax = 60;
  static const int notGoingAlertHoursDefault = 24;
  static const int assignmentLabelMax = 40;
  static const int assignmentsPerEventMax = 20;
  static const int planActivitiesMax = 30;
  static const int planActivityNameMax = 60;
  static const int planActivityMinutesMax = 240;
  static const int planActivityNoteMax = 200;
  static const int planLineupMax = 60;
  static const int planPositionMax = 20;
  static const int planNotesMax = 2000;
  static const int dueTitleMax = 60;
  static const int dueNoteMax = 280;
  static const int dueAmountMaxCents = 1000000;
  static const int duePayHandleMax = 60;
  static const int duesChargesMax = 100;
  static const int duePaymentsMax = 50;
  static const int duePaymentNoteMax = 60;
  static const int dueWaiversMax = 20;
  static const int dueTagLabelMax = 20;
  static const int dueTagLanguagesMax = 20;
  static const int dueSoonDays = 7;
  static const int dueSoonDaysMax = 30;
  static const int duePastDueDays = 10;
  static const int duePastDueDaysMax = 90;
  static const int dueNoticeFromHour = 9;
  static const int dueNoticeUntilHour = 21;
  static const int ledgerTitleMax = 60;
  static const int ledgerNoteMax = 280;
  static const int ledgerPartyMax = 80;
  static const int ledgerAmountMaxCents = 10000000;
  static const int ledgerReceiptsMax = 5;
  static const int documentNameMax = 100;
  static const int documentDescriptionMax = 500;
  static const int documentUrlMax = 2000;
  static const int playTitleMax = 80;
  static const int playNoteMax = 1000;
  static const int playStepsMax = 10;
  static const int playElementsMax = 150;
  static const int playPointsMax = 64;
  static const int playLabelMax = 12;
  static const int playShareDays = 30;
  static const int playShareCodeLength = 10;
  static const int playTextMax = 200;
  static const int playsPerEventMax = 5;
  static const int announcementBannerMax = 280;
  static const int reportNoteMax = 500;
  static const int adminTagLengthMax = 30;
  static const int adminTagsPerItemMax = 10;
  static const int adminTagTargetsMax = 100;
  static const int seriesIntervalMax = 8;
  static const int seriesEventsMax = 400;
  static const int seriesSkipDatesMax = 100;
  static const int seriesMaxMonths = 12;
  static const int groupNameMax = 50;
  static const int groupsPerUserMax = 100;
  static const int groupsCreatedPerUserPerDay = 5;
  static const int membersPerGroupMax = 500;
  static const int playersPerGroupMax = 200;
  static const int guardiansPerPlayerMax = 4;
  static const int contactPhoneMax = 30;
  static const int contactEmailMax = 254;
  static const int emergencyContactsMax = 2;
  static const int emergencyContactNameMax = 60;
  static const int emergencyContactPhoneMax = 30;
  static const int emergencyContactRelationshipMax = 30;
  static const int playerNotesMax = 500;
  static const int walkUpSongMax = 100;
  static const int playerAgeMaxYears = 100;
  static const int pastedRosterLinesMax = 200;
  static const int pastedMembersMax = 100;
  static const int emailInvitesPerBatchMax = 50;
  static const int emailInvitesPerUserPerDay = 50;
  static const int emailInvitesPerGroupPerDay = 200;
  static const int addByEmailPerGroupPerDay = 200;
  static const int inviteRedeemsPerUserPerHour = 20;
  static const int invitePreviewsPerIpPerHour = 60;
  static const int guardianRequestsPerUserPerDay = 10;
  static const int reportsPerUserPerDay = 20;
  static const int directChatsPerUserPerDay = 20;
  static const int clientErrorsPerIpPerHour = 30;
  static const int placeSearchMinLetters = 3;
  static const int placeSearchResultsMax = 5;
  static const int placeSearchesPerDayProd = 320;
  static const int placeSearchesPerDayDev = 30;
  static const int placeLookupsPerDayProd = 322;
  static const int placeLookupsPerDayDev = 30;
  static const int placeLookupsPerUserPerDay = 40;
  static const int securityNoticesPerUserPerDay = 10;
  static const int superAdminEmailsPerDay = 50;
  static const int emailsPerDayProd = 90;
  static const int emailsPerDayDev = 10;
  static const int emailsPerDayMax = 10000;
  static const int emailBulkPercent = 70;
  static const int avatarFilesPerUserMax = 3;
  static const int queryLimitMax = 100;
  static const int unreadCountCap = 100;
  static const int notificationPageSize = 30;
  static const int notificationTtlDays = 90;
  static const int emailFailureTtlDays = 90;
  static const int emailFailureAlertsPerHour = 5;
  static const int emailFailureMessageMax = 300;
  static const int emailFailurePageSize = 30;
  static const int blockedEmailsMax = 500;
  static const int blockedEmailLengthMax = 200;
  static const int auditLogTtlDays = 365;
  static const int rateLimitTtlDays = 2;
  static const int inviteCodeLength = 8;
  static const int emailInviteExpiryDays = 14;
  static const int defaultStorageQuotaMb = 200;
  static const int directChatStorageQuotaMb = 50;
  static const int storageQuotaMaxMb = 51200;
  static const int storageWarnPercent = 90;
  static const int maxUploadMb = 10;
  static const int maxImageMb = 10;
  static const int lastReadThrottleSeconds = 10;
  static const int pinnedMessagesMax = 3;
  static const int deviceStaleDays = 60;
  static const int notificationBodyMax = 140;
  static const int notifyLogTtlDays = 7;
  static const int pushTokensPerSend = 500;
  static const int mutedForeverMs = 253402214400000;
  static const int calendarPastDays = 60;
  static const int calendarFutureDays = 366;
  static const int calendarEventsMax = 500;
  static const int calendarCacheHours = 6;
  static const int calendarFetchedEveryMinutes = 60;
  static const int rsvpEmailPeopleMax = 100;
  static const int rsvpEmailsPerTeamPerDay = 15;
  static const int rsvpEmailsPerTeamPerDayMax = 100;
  static const int rsvpEmailRepeatDays = 7;
  static const int answerLinkTriesPerHour = 20;
  static const int notificationAnswersPerHour = 60;
  static const int answersWaitingDays = 7;
  static const int pesterDaysDefault = 3;
  static const int pesterHoursDefault = 3;
  static const int pesterDailyHour = 9;
  static const int pesterFromHour = 8;
  static const int pesterUntilHour = 21;
  static const int pesterEmailBulkPercent = 70;
  static const int pesterTeamsMax = 500;
}

/// The team colors (TEAM-1), as ARGB.
const List<int> teamColorValues = [
  0xFF2F5BEA,
  0xFF7BAFD4,
  0xFF1E3A5F,
  0xFF0E7490,
  0xFF0F8A5F,
  0xFF4D7C0F,
  0xFFD4A017,
  0xFFA16207,
  0xFFC2410C,
  0xFFB91C1C,
  0xFF7F1D1D,
  0xFFBE185D,
  0xFF7C3AED,
  0xFF334155,
  0xFF111111,
];

/// Team colors taken out of the palette, as ARGB, each with the one it
/// shows as now (TEAM-5).
const Map<int, int> retiredTeamColorValues = {
  0xFF1D4ED8: 0xFF2F5BEA,
  0xFF9333EA: 0xFF7C3AED,
};

/// The reminder times an event can have, in minutes before (SCHED-3).
const List<int> reminderOffsetsMinutes = [15, 60, 120, 1440, 2880, 10080];

/// How close to an event's start a player's Can't go tells the team's coaches and admins (#197), in hours, as a team's admins pick it: 0 is any time before the start.
const List<int> notGoingAlertHourChoices = [12, 24, 48, 0];

/// How many days before an event Pester mode starts its daily reminders (#202), as a team's admins pick it.
const List<int> pesterDayChoices = [1, 2, 3, 5, 7];

/// How many hours before an event Pester mode starts its hourly pushes and emails (#202, #207: up to 24), as a team's admins pick it.
const List<int> pesterHourChoices = [1, 2, 3, 4, 6, 8, 12, 24];

/// The photo types the app uploads and the rules take (#131): no SVG, which can carry its own script.
const List<String> photoContentTypes = [
  'image/jpeg',
  'image/png',
  'image/gif',
  'image/webp',
  'image/heic',
  'image/heif',
];

enum DueStatus {
  owed('owed'),
  paid('paid'),
  waived('waived');

  const DueStatus(this.value);

  /// The string stored in Firestore.
  final String value;

  static DueStatus? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum DueTag {
  unpaid('unpaid'),
  partlyPaid('partlyPaid'),
  paid('paid'),
  waived('waived'),
  dueSoon('dueSoon'),
  dueToday('dueToday'),
  pastDue('pastDue');

  const DueTag(this.value);

  /// The string stored in Firestore.
  final String value;

  static DueTag? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum LedgerDirection {
  moneyIn('moneyIn'),
  moneyOut('moneyOut');

  const LedgerDirection(this.value);

  /// The string stored in Firestore.
  final String value;

  static LedgerDirection? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum LedgerCategory {
  dues('dues'),
  fees('fees'),
  tournaments('tournaments'),
  uniforms('uniforms'),
  equipment('equipment'),
  fields('fields'),
  officials('officials'),
  travel('travel'),
  food('food'),
  fundraising('fundraising'),
  sponsorship('sponsorship'),
  donation('donation'),
  refund('refund'),
  startingBalance('startingBalance'),
  other('other');

  const LedgerCategory(this.value);

  /// The string stored in Firestore.
  final String value;

  static LedgerCategory? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum LedgerMethod {
  cash('cash'),
  check('check'),
  venmo('venmo'),
  cashApp('cashApp'),
  zelle('zelle'),
  paypal('paypal'),
  card('card'),
  bankTransfer('bankTransfer'),
  other('other');

  const LedgerMethod(this.value);

  /// The string stored in Firestore.
  final String value;

  static LedgerMethod? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum LedgerLevel {
  read('read'),
  readWrite('readWrite');

  const LedgerLevel(this.value);

  /// The string stored in Firestore.
  final String value;

  static LedgerLevel? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum LedgerSource {
  manual('manual'),
  dues('dues');

  const LedgerSource(this.value);

  /// The string stored in Firestore.
  final String value;

  static LedgerSource? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum LedgerRemovedReason {
  paymentUndone('paymentUndone'),
  dueDeleted('dueDeleted');

  const LedgerRemovedReason(this.value);

  /// The string stored in Firestore.
  final String value;

  static LedgerRemovedReason? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum UserStatus {
  provisioned('provisioned'),
  active('active'),
  disabled('disabled');

  const UserStatus(this.value);

  /// The string stored in Firestore.
  final String value;

  static UserStatus? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum ThemePreference {
  system('system'),
  light('light'),
  dark('dark'),
  candy('candy'),
  arena('arena'),
  olive('olive');

  const ThemePreference(this.value);

  /// The string stored in Firestore.
  final String value;

  static ThemePreference? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum TeamScheme {
  army('army'),
  darkarmy('darkarmy'),
  light('light'),
  dark('dark'),
  navy('navy'),
  sky('sky'),
  skyblue('skyblue'),
  candypop('candypop'),
  wildcat('wildcat'),
  purplegold('purplegold'),
  scoreboard('scoreboard'),
  graphite('graphite'),
  tealwave('tealwave'),
  tropicblue('tropicblue'),
  deserttan('deserttan'),
  sugarrush('sugarrush'),
  uglysweatergreen('uglysweatergreen'),
  custom1('custom1'),
  custom2('custom2'),
  custom3('custom3'),
  custom4('custom4'),
  custom5('custom5'),
  custom6('custom6'),
  custom7('custom7'),
  custom8('custom8'),
  custom9('custom9'),
  custom10('custom10'),
  custom11('custom11'),
  custom12('custom12');

  const TeamScheme(this.value);

  /// The string stored in Firestore.
  final String value;

  static TeamScheme? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum AvatarColor {
  blueRaspberry('blueRaspberry'),
  lemon('lemon'),
  mint('mint'),
  grape('grape'),
  bubblegum('bubblegum'),
  tangerine('tangerine'),
  cherry('cherry');

  const AvatarColor(this.value);

  /// The string stored in Firestore.
  final String value;

  static AvatarColor? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum GroupKind {
  team('team'),
  group('group'),
  direct('direct');

  const GroupKind(this.value);

  /// The string stored in Firestore.
  final String value;

  static GroupKind? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum TeamPlan {
  free('free'),
  pro('pro'),
  premium('premium');

  const TeamPlan(this.value);

  /// The string stored in Firestore.
  final String value;

  static TeamPlan? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum PlanFeature {
  specialSchemes('specialSchemes'),
  pesterMode('pesterMode');

  const PlanFeature(this.value);

  /// The string stored in Firestore.
  final String value;

  static PlanFeature? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum KillSwitch {
  pushes('pushes'),
  emails('emails'),
  teamCreation('teamCreation'),
  privateMessages('privateMessages'),
  signups('signups'),
  googleLogins('googleLogins'),
  appleLogins('appleLogins'),
  emailLogins('emailLogins'),
  teamJoins('teamJoins'),
  uploads('uploads'),
  maps('maps');

  const KillSwitch(this.value);

  /// The string stored in Firestore.
  final String value;

  static KillSwitch? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum Sport {
  baseball('baseball'),
  basketball('basketball'),
  football('football'),
  hockey('hockey'),
  lacrosse('lacrosse'),
  soccer('soccer'),
  softball('softball'),
  volleyball('volleyball'),
  other('other');

  const Sport(this.value);

  /// The string stored in Firestore.
  final String value;

  static Sport? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum MemberRole {
  owner('owner'),
  admin('admin'),
  member('member'),
  participant('participant');

  const MemberRole(this.value);

  /// The string stored in Firestore.
  final String value;

  static MemberRole? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum NotificationLevel {
  all('all'),
  important('important'),
  none('none');

  const NotificationLevel(this.value);

  /// The string stored in Firestore.
  final String value;

  static NotificationLevel? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum MessageType {
  text('text'),
  image('image'),
  poll('poll'),
  event('event'),
  system('system');

  const MessageType(this.value);

  /// The string stored in Firestore.
  final String value;

  static MessageType? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum Reaction {
  like('like'),
  love('love'),
  dislike('dislike'),
  laugh('laugh'),
  fire('fire'),
  clap('clap'),
  party('party'),
  hundred('hundred'),
  pray('pray'),
  wow('wow'),
  sad('sad'),
  angry('angry'),
  baseball('baseball'),
  basketball('basketball'),
  soccer('soccer'),
  trophy('trophy');

  const Reaction(this.value);

  /// The string stored in Firestore.
  final String value;

  static Reaction? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum EventType {
  game('game'),
  scrimmage('scrimmage'),
  practice('practice'),
  meeting('meeting'),
  social('social'),
  other('other');

  const EventType(this.value);

  /// The string stored in Firestore.
  final String value;

  static EventType? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum HomeAway {
  home('home'),
  away('away');

  const HomeAway(this.value);

  /// The string stored in Firestore.
  final String value;

  static HomeAway? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum PlayerStatus {
  active('active'),
  pending('pending');

  const PlayerStatus(this.value);

  /// The string stored in Firestore.
  final String value;

  static PlayerStatus? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum PlayerRelation {
  self('self'),
  guardian('guardian');

  const PlayerRelation(this.value);

  /// The string stored in Firestore.
  final String value;

  static PlayerRelation? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum GuardianTitle {
  guardian('guardian'),
  parent('parent');

  const GuardianTitle(this.value);

  /// The string stored in Firestore.
  final String value;

  static GuardianTitle? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum HereFor {
  later('later'),
  nobody('nobody');

  const HereFor(this.value);

  /// The string stored in Firestore.
  final String value;

  static HereFor? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum ParticipantType {
  member('member'),
  player('player');

  const ParticipantType(this.value);

  /// The string stored in Firestore.
  final String value;

  static ParticipantType? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum RsvpStatus {
  going('going'),
  maybe('maybe'),
  notGoing('not_going');

  const RsvpStatus(this.value);

  /// The string stored in Firestore.
  final String value;

  static RsvpStatus? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum AssignmentKind {
  snacks('snacks'),
  drinks('drinks'),
  scorekeeper('scorekeeper'),
  dj('dj'),
  other('other');

  const AssignmentKind(this.value);

  /// The string stored in Firestore.
  final String value;

  static AssignmentKind? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum DocumentKind {
  file('file'),
  link('link');

  const DocumentKind(this.value);

  /// The string stored in Firestore.
  final String value;

  static DocumentKind? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum PlayBoard {
  baseball('baseball'),
  basketball('basketball'),
  soccer('soccer'),
  football('football'),
  volleyball('volleyball'),
  blank('blank');

  const PlayBoard(this.value);

  /// The string stored in Firestore.
  final String value;

  static PlayBoard? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum HeaderStyle {
  camo('camo'),
  digital('digital'),
  topo('topo'),
  playbook('playbook'),
  stripes('stripes'),
  halftone('halftone');

  const HeaderStyle(this.value);

  /// The string stored in Firestore.
  final String value;

  static HeaderStyle? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum CampColor {
  page('page'),
  panel('panel'),
  tabBar('tabBar'),
  ink('ink'),
  shadow('shadow'),
  text('text'),
  muted('muted'),
  panelText('panelText'),
  panelMuted('panelMuted'),
  headerLettering('headerLettering'),
  mustard('mustard'),
  balloon('balloon'),
  red('red'),
  blue('blue'),
  green('green'),
  orange('orange'),
  purple('purple'),
  unansweredTag('unansweredTag'),
  answerRow('answerRow'),
  toolsRow('toolsRow'),
  disabledIcon('disabledIcon'),
  camoGround('camoGround'),
  camoBig('camoBig'),
  camoMid('camoMid'),
  camoSmall('camoSmall'),
  ballChain('ballChain');

  const CampColor(this.value);

  /// The string stored in Firestore.
  final String value;

  static CampColor? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum ReportReason {
  spam('spam'),
  harassment('harassment'),
  inappropriate('inappropriate'),
  other('other');

  const ReportReason(this.value);

  /// The string stored in Firestore.
  final String value;

  static ReportReason? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum ReportStatus {
  open('open'),
  actioned('actioned'),
  dismissed('dismissed');

  const ReportStatus(this.value);

  /// The string stored in Firestore.
  final String value;

  static ReportStatus? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum DevicePlatform {
  ios('ios'),
  android('android'),
  web('web');

  const DevicePlatform(this.value);

  /// The string stored in Firestore.
  final String value;

  static DevicePlatform? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum NotifyKind {
  message('message'),
  reply('reply'),
  addedToTeam('addedToTeam'),
  madeAdmin('madeAdmin'),
  guardianRequest('guardianRequest'),
  guardianApproved('guardianApproved'),
  playerAdded('playerAdded'),
  contentReported('contentReported'),
  storageWarning('storageWarning'),
  pollCreated('pollCreated'),
  pollClosed('pollClosed'),
  pollVoteReplaced('pollVoteReplaced'),
  eventCreated('eventCreated'),
  eventChanged('eventChanged'),
  eventReminder('eventReminder'),
  documentAdded('documentAdded'),
  mention('mention'),
  announcement('announcement'),
  directMessage('directMessage'),
  playerNotGoing('playerNotGoing'),
  emailFailed('emailFailed'),
  due('due');

  const NotifyKind(this.value);

  /// The string stored in Firestore.
  final String value;

  static NotifyKind? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum NotificationPref {
  messages('messages'),
  directMessages('directMessages'),
  replies('replies'),
  mentions('mentions'),
  polls('polls'),
  eventsNew('eventsNew'),
  eventsChanged('eventsChanged'),
  reminders('reminders'),
  documents('documents'),
  playerNotGoing('playerNotGoing'),
  dues('dues');

  const NotificationPref(this.value);

  /// The string stored in Firestore.
  final String value;

  static NotificationPref? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

enum NotifyChannel {
  messages('messages'),
  replies('replies'),
  team('team'),
  polls('polls'),
  events('events'),
  documents('documents');

  const NotifyChannel(this.value);

  /// The string stored in Firestore.
  final String value;

  static NotifyChannel? tryParse(String? value) {
    for (final e in values) {
      if (e.value == value) return e;
    }
    return null;
  }
}

/// How a notification kind behaves (NOTIF-2).
class NotifyKindInfo {
  const NotifyKindInfo({
    required this.important,
    required this.pref,
    required this.center,
    required this.channel,
  });

  /// Pushes even at a team's "Important only" level.
  final bool important;

  /// The global switch that turns it off, if any (NOTIF-4).
  final NotificationPref? pref;

  /// Listed in the notification center (NOTIF-11).
  final bool center;
  final NotifyChannel channel;
}

const Map<NotifyKind, NotifyKindInfo> notifyKindInfo = {
  NotifyKind.message: NotifyKindInfo(
    important: false,
    pref: NotificationPref.messages,
    center: false,
    channel: NotifyChannel.messages,
  ),
  NotifyKind.reply: NotifyKindInfo(
    important: true,
    pref: NotificationPref.replies,
    center: true,
    channel: NotifyChannel.replies,
  ),
  NotifyKind.addedToTeam: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.madeAdmin: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.guardianRequest: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.guardianApproved: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.playerAdded: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.contentReported: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.storageWarning: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.pollCreated: NotifyKindInfo(
    important: false,
    pref: NotificationPref.polls,
    center: true,
    channel: NotifyChannel.polls,
  ),
  NotifyKind.pollClosed: NotifyKindInfo(
    important: false,
    pref: NotificationPref.polls,
    center: true,
    channel: NotifyChannel.polls,
  ),
  NotifyKind.pollVoteReplaced: NotifyKindInfo(
    important: true,
    pref: NotificationPref.polls,
    center: true,
    channel: NotifyChannel.polls,
  ),
  NotifyKind.eventCreated: NotifyKindInfo(
    important: false,
    pref: NotificationPref.eventsNew,
    center: true,
    channel: NotifyChannel.events,
  ),
  NotifyKind.eventChanged: NotifyKindInfo(
    important: true,
    pref: NotificationPref.eventsChanged,
    center: true,
    channel: NotifyChannel.events,
  ),
  NotifyKind.eventReminder: NotifyKindInfo(
    important: true,
    pref: NotificationPref.reminders,
    center: true,
    channel: NotifyChannel.events,
  ),
  NotifyKind.documentAdded: NotifyKindInfo(
    important: false,
    pref: NotificationPref.documents,
    center: true,
    channel: NotifyChannel.documents,
  ),
  NotifyKind.mention: NotifyKindInfo(
    important: true,
    pref: NotificationPref.mentions,
    center: true,
    channel: NotifyChannel.replies,
  ),
  NotifyKind.announcement: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.directMessage: NotifyKindInfo(
    important: true,
    pref: NotificationPref.directMessages,
    center: false,
    channel: NotifyChannel.messages,
  ),
  NotifyKind.playerNotGoing: NotifyKindInfo(
    important: true,
    pref: NotificationPref.playerNotGoing,
    center: true,
    channel: NotifyChannel.events,
  ),
  NotifyKind.emailFailed: NotifyKindInfo(
    important: true,
    pref: null,
    center: true,
    channel: NotifyChannel.team,
  ),
  NotifyKind.due: NotifyKindInfo(
    important: true,
    pref: NotificationPref.dues,
    center: true,
    channel: NotifyChannel.team,
  ),
};

/// The theme editor's see-through colors (#135), each with what shows through it, in the order they are worked out.
const Map<String, String> campSeeThroughOver = {
  'panel': 'page',
  'answerRow': 'panel',
  'toolsRow': 'page',
  'camoBig': 'camoGround',
  'camoMid': 'camoGround',
  'camoSmall': 'camoGround',
  'mustard': 'page',
  'balloon': 'page',
  'red': 'page',
  'blue': 'page',
  'green': 'page',
  'orange': 'page',
  'purple': 'page',
  'unansweredTag': 'panel',
  'ballChain': 'page',
};

/// Where config/app.campThemes keeps a scheme's theme editor changes when that is not under its stored value (#151), by stored value.
const Map<String, String> campThemeKeys = {
  'dark': 'noir',
  'graphite': 'nightfall',
};

/// The special edition color schemes (#200): a super admin turns one on for a team for a while, and no picker offers them.
const List<TeamScheme> specialEditionSchemes = [TeamScheme.uglysweatergreen];

/// The words a team's language filter masks (SAFE-7), from shared/strong_language.json.
const List<String> strongLanguage = [
  'fuck*',
  'motherfuck*',
  'clusterfuck*',
  'shit*',
  'bullshit*',
  'dipshit*',
  'horseshit*',
  'apeshit',
  'batshit',
  'cunt*',
  'asshole*',
  'asshat*',
  'assclown*',
  'dumbass*',
  'jackass*',
  'fatass*',
  'smartass*',
  'bitch*',
  'sonofabitch',
  'bastard*',
  'dickhead*',
  'dickwad*',
  'cock',
  'cocks',
  'cocksuck*',
  'prick',
  'pricks',
  'twat*',
  'wank*',
  'douche*',
  'goddamn*',
  'pussy',
  'pussies',
  'slut*',
  'whore*',
  'skank*',
  'tits',
  'titties',
  'blowjob*',
  'handjob*',
  'cumshot*',
  'jizz*',
  'dildo*',
  'jackoff',
  'jerkoff',
  'nigger*',
  'nigga*',
  'faggot*',
  'fagot*',
  'fag',
  'fags',
  'dyke',
  'dykes',
  'tranny',
  'trannies',
  'retard',
  'retards',
  'retarded',
  'spic',
  'spics',
  'kike',
  'kikes',
  'chink',
  'chinks',
  'gook',
  'gooks',
  'wetback*',
  'beaner*',
  'raghead*',
  'towelhead*',
  'coon',
  'coons',
  'jap',
  'japs',
  'paki',
  'pakis',
];

/// The letters chat search reads as plain ones (CHAT-20), from shared/search_words.json.
const Map<String, String> searchFolds = {
  'ß': 'ss',
  'à': 'a',
  'á': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'å': 'a',
  'æ': 'ae',
  'ç': 'c',
  'è': 'e',
  'é': 'e',
  'ê': 'e',
  'ë': 'e',
  'ì': 'i',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ð': 'd',
  'ñ': 'n',
  'ò': 'o',
  'ó': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ø': 'o',
  'ù': 'u',
  'ú': 'u',
  'û': 'u',
  'ü': 'u',
  'ý': 'y',
  'þ': 'th',
  'ÿ': 'y',
  'ā': 'a',
  'ă': 'a',
  'ą': 'a',
  'ć': 'c',
  'ĉ': 'c',
  'ċ': 'c',
  'č': 'c',
  'ď': 'd',
  'đ': 'd',
  'ē': 'e',
  'ĕ': 'e',
  'ė': 'e',
  'ę': 'e',
  'ě': 'e',
  'ĝ': 'g',
  'ğ': 'g',
  'ġ': 'g',
  'ģ': 'g',
  'ĥ': 'h',
  'ħ': 'h',
  'ĩ': 'i',
  'ī': 'i',
  'ĭ': 'i',
  'į': 'i',
  'ı': 'i',
  'ĳ': 'ij',
  'ĵ': 'j',
  'ķ': 'k',
  'ĺ': 'l',
  'ļ': 'l',
  'ľ': 'l',
  'ŀ': 'l',
  'ł': 'l',
  'ń': 'n',
  'ņ': 'n',
  'ň': 'n',
  'ō': 'o',
  'ŏ': 'o',
  'ő': 'o',
  'œ': 'oe',
  'ŕ': 'r',
  'ŗ': 'r',
  'ř': 'r',
  'ś': 's',
  'ŝ': 's',
  'ş': 's',
  'š': 's',
  'ţ': 't',
  'ť': 't',
  'ŧ': 't',
  'ũ': 'u',
  'ū': 'u',
  'ŭ': 'u',
  'ů': 'u',
  'ű': 'u',
  'ų': 'u',
  'ŵ': 'w',
  'ŷ': 'y',
  'ź': 'z',
  'ż': 'z',
  'ž': 'z',
  'ſ': 's',
  'ƒ': 'f',
  'ơ': 'o',
  'ư': 'u',
  'ǆ': 'dz',
  'ǉ': 'lj',
  'ǌ': 'nj',
  'ǎ': 'a',
  'ǐ': 'i',
  'ǒ': 'o',
  'ǔ': 'u',
  'ǖ': 'u',
  'ǘ': 'u',
  'ǚ': 'u',
  'ǜ': 'u',
  'ǟ': 'a',
  'ǡ': 'a',
  'ǧ': 'g',
  'ǩ': 'k',
  'ǫ': 'o',
  'ǭ': 'o',
  'ǰ': 'j',
  'ǳ': 'dz',
  'ǵ': 'g',
  'ǹ': 'n',
  'ǻ': 'a',
  'ȁ': 'a',
  'ȃ': 'a',
  'ȅ': 'e',
  'ȇ': 'e',
  'ȉ': 'i',
  'ȋ': 'i',
  'ȍ': 'o',
  'ȏ': 'o',
  'ȑ': 'r',
  'ȓ': 'r',
  'ȕ': 'u',
  'ȗ': 'u',
  'ș': 's',
  'ț': 't',
  'ȟ': 'h',
  'ȧ': 'a',
  'ȩ': 'e',
  'ȫ': 'o',
  'ȭ': 'o',
  'ȯ': 'o',
  'ȱ': 'o',
  'ȳ': 'y',
  'ς': 'σ',
  'ḁ': 'a',
  'ḃ': 'b',
  'ḅ': 'b',
  'ḇ': 'b',
  'ḉ': 'c',
  'ḋ': 'd',
  'ḍ': 'd',
  'ḏ': 'd',
  'ḑ': 'd',
  'ḓ': 'd',
  'ḕ': 'e',
  'ḗ': 'e',
  'ḙ': 'e',
  'ḛ': 'e',
  'ḝ': 'e',
  'ḟ': 'f',
  'ḡ': 'g',
  'ḣ': 'h',
  'ḥ': 'h',
  'ḧ': 'h',
  'ḩ': 'h',
  'ḫ': 'h',
  'ḭ': 'i',
  'ḯ': 'i',
  'ḱ': 'k',
  'ḳ': 'k',
  'ḵ': 'k',
  'ḷ': 'l',
  'ḹ': 'l',
  'ḻ': 'l',
  'ḽ': 'l',
  'ḿ': 'm',
  'ṁ': 'm',
  'ṃ': 'm',
  'ṅ': 'n',
  'ṇ': 'n',
  'ṉ': 'n',
  'ṋ': 'n',
  'ṍ': 'o',
  'ṏ': 'o',
  'ṑ': 'o',
  'ṓ': 'o',
  'ṕ': 'p',
  'ṗ': 'p',
  'ṙ': 'r',
  'ṛ': 'r',
  'ṝ': 'r',
  'ṟ': 'r',
  'ṡ': 's',
  'ṣ': 's',
  'ṥ': 's',
  'ṧ': 's',
  'ṩ': 's',
  'ṫ': 't',
  'ṭ': 't',
  'ṯ': 't',
  'ṱ': 't',
  'ṳ': 'u',
  'ṵ': 'u',
  'ṷ': 'u',
  'ṹ': 'u',
  'ṻ': 'u',
  'ṽ': 'v',
  'ṿ': 'v',
  'ẁ': 'w',
  'ẃ': 'w',
  'ẅ': 'w',
  'ẇ': 'w',
  'ẉ': 'w',
  'ẋ': 'x',
  'ẍ': 'x',
  'ẏ': 'y',
  'ẑ': 'z',
  'ẓ': 'z',
  'ẕ': 'z',
  'ẖ': 'h',
  'ẗ': 't',
  'ẘ': 'w',
  'ẙ': 'y',
  'ẛ': 's',
  'ạ': 'a',
  'ả': 'a',
  'ấ': 'a',
  'ầ': 'a',
  'ẩ': 'a',
  'ẫ': 'a',
  'ậ': 'a',
  'ắ': 'a',
  'ằ': 'a',
  'ẳ': 'a',
  'ẵ': 'a',
  'ặ': 'a',
  'ẹ': 'e',
  'ẻ': 'e',
  'ẽ': 'e',
  'ế': 'e',
  'ề': 'e',
  'ể': 'e',
  'ễ': 'e',
  'ệ': 'e',
  'ỉ': 'i',
  'ị': 'i',
  'ọ': 'o',
  'ỏ': 'o',
  'ố': 'o',
  'ồ': 'o',
  'ổ': 'o',
  'ỗ': 'o',
  'ộ': 'o',
  'ớ': 'o',
  'ờ': 'o',
  'ở': 'o',
  'ỡ': 'o',
  'ợ': 'o',
  'ụ': 'u',
  'ủ': 'u',
  'ứ': 'u',
  'ừ': 'u',
  'ử': 'u',
  'ữ': 'u',
  'ự': 'u',
  'ỳ': 'y',
  'ỵ': 'y',
  'ỷ': 'y',
  'ỹ': 'y',
};

/// The words chat search skips (CHAT-20), from shared/search_words.json.
const Set<String> searchStopWords = {
  'an',
  'and',
  'are',
  'as',
  'at',
  'be',
  'but',
  'by',
  'can',
  'cant',
  'do',
  'dont',
  'for',
  'from',
  'had',
  'has',
  'have',
  'he',
  'her',
  'him',
  'his',
  'how',
  'if',
  'im',
  'in',
  'into',
  'is',
  'it',
  'its',
  'ive',
  'me',
  'my',
  'no',
  'not',
  'of',
  'on',
  'or',
  'our',
  'she',
  'so',
  'than',
  'that',
  'thats',
  'the',
  'their',
  'them',
  'then',
  'there',
  'these',
  'they',
  'this',
  'those',
  'to',
  'too',
  'up',
  'us',
  'was',
  'we',
  'were',
  'what',
  'when',
  'where',
  'which',
  'who',
  'will',
  'with',
  'wont',
  'would',
  'you',
  'youre',
  'your',
};
