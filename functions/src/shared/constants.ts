// GENERATED from shared/constants.json by tools/gen_constants.dart. Do not edit.

export const ID_SEPARATOR = '_';
export const INVITE_CODE_ALPHABET = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

export const Collections = {
  users: 'users',
  devices: 'devices',
  userBlocks: 'userBlocks',
  groups: 'groups',
  groupMembers: 'groupMembers',
  memberContacts: 'memberContacts',
  leftReadOnly: 'leftReadOnly',
  players: 'players',
  playerGuardians: 'playerGuardians',
  playerDetails: 'playerDetails',
  guardianRequests: 'guardianRequests',
  invites: 'invites',
  messages: 'messages',
  polls: 'polls',
  pollVotes: 'pollVotes',
  pollPlayerVotes: 'pollPlayerVotes',
  eventSeries: 'eventSeries',
  events: 'events',
  rsvps: 'rsvps',
  rsvpNotes: 'rsvpNotes',
  eventPlans: 'eventPlans',
  groupDocuments: 'groupDocuments',
  notifications: 'notifications',
  reports: 'reports',
  auditLogs: 'auditLogs',
  rateLimits: 'rateLimits',
  config: 'config',
  notifyLog: 'notifyLog',
  notifyRetries: 'notifyRetries',
  heldNotices: 'heldNotices',
  plays: 'plays',
  playShares: 'playShares',
  calendarLinks: 'calendarLinks',
  teamCalendars: 'teamCalendars',
  answerLinks: 'answerLinks',
  assignments: 'assignments',
  dues: 'dues',
  dueCharges: 'dueCharges',
  duesPayments: 'duesPayments',
  duesAdmins: 'duesAdmins',
  ledgerEntries: 'ledgerEntries',
  ledgerAccess: 'ledgerAccess',
  ledgerSummaries: 'ledgerSummaries',
  ops: 'ops',
  emailFailures: 'emailFailures',
  teamTags: 'teamTags',
  userTags: 'userTags',
} as const;

export const Limits = {
  campCustomColorSlots: 12,
  campOpacityMinPercent: 50,
  messageTextMax: 4000,
  messageAttachmentsMax: 10,
  messagePageSize: 50,
  messageMinIntervalMs: 1000,
  mentionsMax: 20,
  searchWordsMax: 100,
  searchWordLengthMax: 30,
  searchPageSize: 20,
  pollQuestionMax: 200,
  pollOptionsMin: 2,
  pollOptionsMax: 10,
  pollOptionTextMax: 80,
  eventRemindersMax: 6,
  eventTitleMax: 100,
  eventNotesMax: 2000,
  eventCancelNoteMax: 200,
  eventWebsiteMax: 500,
  locationNameMax: 100,
  locationAddressMax: 200,
  locationNoteMax: 100,
  placeIdMax: 300,
  opponentMax: 60,
  arriveMinutesMax: 240,
  rsvpNoteMax: 60,
  notGoingAlertHoursDefault: 24,
  assignmentLabelMax: 40,
  assignmentsPerEventMax: 20,
  planActivitiesMax: 30,
  planActivityNameMax: 60,
  planActivityMinutesMax: 240,
  planActivityNoteMax: 200,
  planLineupMax: 60,
  planPositionMax: 20,
  planNotesMax: 2000,
  dueTitleMax: 60,
  dueNoteMax: 280,
  dueAmountMaxCents: 1000000,
  duePayHandleMax: 60,
  duesChargesMax: 100,
  duePaymentsMax: 50,
  duePaymentNoteMax: 60,
  dueWaiversMax: 20,
  dueTagLabelMax: 20,
  dueTagLanguagesMax: 20,
  dueSoonDays: 7,
  dueSoonDaysMax: 30,
  duePastDueDays: 10,
  duePastDueDaysMax: 90,
  dueNoticeFromHour: 9,
  dueNoticeUntilHour: 21,
  ledgerTitleMax: 60,
  ledgerNoteMax: 280,
  ledgerPartyMax: 80,
  ledgerAmountMaxCents: 10000000,
  ledgerReceiptsMax: 5,
  documentNameMax: 100,
  documentDescriptionMax: 500,
  documentUrlMax: 2000,
  playTitleMax: 80,
  playNoteMax: 1000,
  playStepsMax: 10,
  playElementsMax: 150,
  playPointsMax: 64,
  playLabelMax: 12,
  playShareDays: 30,
  playShareCodeLength: 10,
  playTextMax: 200,
  playsPerEventMax: 5,
  announcementBannerMax: 280,
  reportNoteMax: 500,
  adminTagLengthMax: 30,
  adminTagsPerItemMax: 10,
  adminTagTargetsMax: 100,
  seriesIntervalMax: 8,
  seriesEventsMax: 400,
  seriesSkipDatesMax: 100,
  seriesMaxMonths: 12,
  groupNameMax: 50,
  groupsPerUserMax: 100,
  groupsCreatedPerUserPerDay: 5,
  membersPerGroupMax: 500,
  playersPerGroupMax: 200,
  guardiansPerPlayerMax: 4,
  contactPhoneMax: 30,
  contactEmailMax: 254,
  emergencyContactsMax: 2,
  emergencyContactNameMax: 60,
  emergencyContactPhoneMax: 30,
  emergencyContactRelationshipMax: 30,
  playerNotesMax: 500,
  walkUpSongMax: 100,
  playerAgeMaxYears: 100,
  pastedRosterLinesMax: 200,
  pastedMembersMax: 100,
  emailInvitesPerBatchMax: 50,
  emailInvitesPerUserPerDay: 50,
  emailInvitesPerGroupPerDay: 200,
  addByEmailPerGroupPerDay: 200,
  inviteRedeemsPerUserPerHour: 20,
  invitePreviewsPerIpPerHour: 60,
  guardianRequestsPerUserPerDay: 10,
  reportsPerUserPerDay: 20,
  directChatsPerUserPerDay: 20,
  clientErrorsPerIpPerHour: 30,
  placeSearchMinLetters: 3,
  placeSearchResultsMax: 5,
  placeSearchesPerDayProd: 320,
  placeSearchesPerDayDev: 30,
  placeLookupsPerDayProd: 322,
  placeLookupsPerDayDev: 30,
  placeLookupsPerUserPerDay: 40,
  securityNoticesPerUserPerDay: 10,
  superAdminEmailsPerDay: 50,
  emailsPerDayProd: 90,
  emailsPerDayDev: 10,
  emailsPerDayMax: 10000,
  emailBulkPercent: 70,
  avatarFilesPerUserMax: 3,
  queryLimitMax: 100,
  unreadCountCap: 100,
  notificationPageSize: 30,
  notificationTtlDays: 90,
  emailFailureTtlDays: 90,
  emailFailureAlertsPerHour: 5,
  emailFailureMessageMax: 300,
  emailFailurePageSize: 30,
  blockedEmailsMax: 500,
  blockedEmailLengthMax: 200,
  auditLogTtlDays: 365,
  rateLimitTtlDays: 2,
  inviteCodeLength: 8,
  emailInviteExpiryDays: 14,
  defaultStorageQuotaMb: 200,
  directChatStorageQuotaMb: 50,
  storageQuotaMaxMb: 51200,
  storageWarnPercent: 90,
  maxUploadMb: 10,
  maxImageMb: 10,
  lastReadThrottleSeconds: 10,
  pinnedMessagesMax: 3,
  deviceStaleDays: 60,
  notificationBodyMax: 140,
  notifyLogTtlDays: 7,
  pushTokensPerSend: 500,
  mutedForeverMs: 253402214400000,
  calendarPastDays: 60,
  calendarFutureDays: 366,
  calendarEventsMax: 500,
  calendarCacheHours: 6,
  calendarFetchedEveryMinutes: 60,
  rsvpEmailPeopleMax: 100,
  rsvpEmailsPerTeamPerDay: 15,
  rsvpEmailsPerTeamPerDayMax: 100,
  rsvpEmailRepeatDays: 7,
  answerLinkTriesPerHour: 20,
  notificationAnswersPerHour: 60,
  answersWaitingDays: 7,
  pesterDaysDefault: 3,
  pesterHoursDefault: 3,
  pesterDailyHour: 9,
  pesterFromHour: 8,
  pesterUntilHour: 21,
  pesterEmailBulkPercent: 70,
  pesterTeamsMax: 500,
} as const;

export const TEAM_COLORS = [
  '#2F5BEA',
  '#7BAFD4',
  '#1E3A5F',
  '#0E7490',
  '#0F8A5F',
  '#4D7C0F',
  '#D4A017',
  '#A16207',
  '#C2410C',
  '#B91C1C',
  '#7F1D1D',
  '#BE185D',
  '#7C3AED',
  '#334155',
  '#111111',
] as const;

/** Team colors taken out of the palette, each with the one it shows as now (TEAM-5). Never written; firestore.rules still accepts them. */
export const RETIRED_TEAM_COLORS = {
  '#1D4ED8': '#2F5BEA',
  '#9333EA': '#7C3AED',
} as const;

export const REMINDER_OFFSETS_MINUTES = [15, 60, 120, 1440, 2880, 10080] as const;

/** How close to an event's start a player's Can't go tells the team's coaches and admins (#197), in hours, as a team's admins pick it: 0 is any time before the start. */
export const NOT_GOING_ALERT_HOURS = [12, 24, 48, 0] as const;

/** How many days before an event Pester mode starts its daily reminders (#202), as a team's admins pick it. */
export const PESTER_DAYS = [1, 2, 3, 5, 7] as const;

/** How many hours before an event Pester mode starts its hourly pushes and emails (#202, #207: up to 24), as a team's admins pick it. */
export const PESTER_HOURS = [1, 2, 3, 4, 6, 8, 12, 24] as const;

/** The photo types the app uploads and the rules take (#131): no SVG, which can carry its own script. */
export const PHOTO_CONTENT_TYPES = ['image/jpeg', 'image/png', 'image/gif', 'image/webp', 'image/heic', 'image/heif'] as const;

export const dueStatusValues = ['owed', 'paid', 'waived'] as const;
export type DueStatus = (typeof dueStatusValues)[number];

export const dueTagValues = ['unpaid', 'partlyPaid', 'paid', 'waived', 'dueSoon', 'dueToday', 'pastDue'] as const;
export type DueTag = (typeof dueTagValues)[number];

export const ledgerDirectionValues = ['moneyIn', 'moneyOut'] as const;
export type LedgerDirection = (typeof ledgerDirectionValues)[number];

export const ledgerCategoryValues = ['dues', 'fees', 'tournaments', 'uniforms', 'equipment', 'fields', 'officials', 'travel', 'food', 'fundraising', 'sponsorship', 'donation', 'refund', 'startingBalance', 'other'] as const;
export type LedgerCategory = (typeof ledgerCategoryValues)[number];

export const ledgerMethodValues = ['cash', 'check', 'venmo', 'cashApp', 'zelle', 'paypal', 'card', 'bankTransfer', 'other'] as const;
export type LedgerMethod = (typeof ledgerMethodValues)[number];

export const ledgerLevelValues = ['read', 'readWrite'] as const;
export type LedgerLevel = (typeof ledgerLevelValues)[number];

export const ledgerSourceValues = ['manual', 'dues'] as const;
export type LedgerSource = (typeof ledgerSourceValues)[number];

export const ledgerRemovedReasonValues = ['paymentUndone', 'dueDeleted'] as const;
export type LedgerRemovedReason = (typeof ledgerRemovedReasonValues)[number];

export const userStatusValues = ['provisioned', 'active', 'disabled'] as const;
export type UserStatus = (typeof userStatusValues)[number];

export const themePreferenceValues = ['system', 'light', 'dark', 'candy', 'arena', 'olive'] as const;
export type ThemePreference = (typeof themePreferenceValues)[number];

export const teamSchemeValues = ['army', 'darkarmy', 'light', 'dark', 'navy', 'sky', 'skyblue', 'candypop', 'wildcat', 'purplegold', 'scoreboard', 'graphite', 'tealwave', 'tropicblue', 'deserttan', 'sugarrush', 'uglysweatergreen', 'custom1', 'custom2', 'custom3', 'custom4', 'custom5', 'custom6', 'custom7', 'custom8', 'custom9', 'custom10', 'custom11', 'custom12'] as const;
export type TeamScheme = (typeof teamSchemeValues)[number];

export const avatarColorValues = ['blueRaspberry', 'lemon', 'mint', 'grape', 'bubblegum', 'tangerine', 'cherry'] as const;
export type AvatarColor = (typeof avatarColorValues)[number];

export const groupKindValues = ['team', 'group', 'direct'] as const;
export type GroupKind = (typeof groupKindValues)[number];

export const teamPlanValues = ['free', 'pro', 'premium'] as const;
export type TeamPlan = (typeof teamPlanValues)[number];

export const planFeatureValues = ['specialSchemes', 'pesterMode'] as const;
export type PlanFeature = (typeof planFeatureValues)[number];

export const killSwitchValues = ['pushes', 'emails', 'teamCreation', 'privateMessages', 'signups', 'googleLogins', 'appleLogins', 'emailLogins', 'teamJoins', 'uploads', 'maps'] as const;
export type KillSwitch = (typeof killSwitchValues)[number];

export const sportValues = ['baseball', 'basketball', 'football', 'hockey', 'lacrosse', 'soccer', 'softball', 'volleyball', 'other'] as const;
export type Sport = (typeof sportValues)[number];

export const memberRoleValues = ['owner', 'admin', 'member', 'participant'] as const;
export type MemberRole = (typeof memberRoleValues)[number];

export const notificationLevelValues = ['all', 'important', 'none'] as const;
export type NotificationLevel = (typeof notificationLevelValues)[number];

export const messageTypeValues = ['text', 'image', 'poll', 'event', 'system'] as const;
export type MessageType = (typeof messageTypeValues)[number];

export const reactionValues = ['like', 'love', 'dislike', 'laugh', 'fire', 'clap', 'party', 'hundred', 'pray', 'wow', 'sad', 'angry', 'baseball', 'basketball', 'soccer', 'trophy'] as const;
export type Reaction = (typeof reactionValues)[number];

export const eventTypeValues = ['game', 'scrimmage', 'practice', 'meeting', 'social', 'other'] as const;
export type EventType = (typeof eventTypeValues)[number];

export const homeAwayValues = ['home', 'away'] as const;
export type HomeAway = (typeof homeAwayValues)[number];

export const playerStatusValues = ['active', 'pending'] as const;
export type PlayerStatus = (typeof playerStatusValues)[number];

export const playerRelationValues = ['self', 'guardian'] as const;
export type PlayerRelation = (typeof playerRelationValues)[number];

export const guardianTitleValues = ['guardian', 'parent'] as const;
export type GuardianTitle = (typeof guardianTitleValues)[number];

export const hereForValues = ['later', 'nobody'] as const;
export type HereFor = (typeof hereForValues)[number];

export const participantTypeValues = ['member', 'player'] as const;
export type ParticipantType = (typeof participantTypeValues)[number];

export const rsvpStatusValues = ['going', 'maybe', 'not_going'] as const;
export type RsvpStatus = (typeof rsvpStatusValues)[number];

export const assignmentKindValues = ['snacks', 'drinks', 'scorekeeper', 'dj', 'other'] as const;
export type AssignmentKind = (typeof assignmentKindValues)[number];

export const documentKindValues = ['file', 'link'] as const;
export type DocumentKind = (typeof documentKindValues)[number];

export const playBoardValues = ['baseball', 'basketball', 'soccer', 'football', 'volleyball', 'blank'] as const;
export type PlayBoard = (typeof playBoardValues)[number];

export const headerStyleValues = ['camo', 'digital', 'topo', 'playbook', 'stripes', 'halftone'] as const;
export type HeaderStyle = (typeof headerStyleValues)[number];

export const campColorValues = ['page', 'panel', 'tabBar', 'ink', 'shadow', 'text', 'muted', 'panelText', 'panelMuted', 'headerLettering', 'mustard', 'balloon', 'red', 'blue', 'green', 'orange', 'purple', 'unansweredTag', 'answerRow', 'toolsRow', 'disabledIcon', 'camoGround', 'camoBig', 'camoMid', 'camoSmall', 'ballChain'] as const;
export type CampColor = (typeof campColorValues)[number];

export const reportReasonValues = ['spam', 'harassment', 'inappropriate', 'other'] as const;
export type ReportReason = (typeof reportReasonValues)[number];

export const reportStatusValues = ['open', 'actioned', 'dismissed'] as const;
export type ReportStatus = (typeof reportStatusValues)[number];

export const devicePlatformValues = ['ios', 'android', 'web'] as const;
export type DevicePlatform = (typeof devicePlatformValues)[number];

export const notifyKindValues = ['message', 'reply', 'addedToTeam', 'madeAdmin', 'guardianRequest', 'guardianApproved', 'playerAdded', 'contentReported', 'storageWarning', 'pollCreated', 'pollClosed', 'pollVoteReplaced', 'eventCreated', 'eventChanged', 'eventReminder', 'documentAdded', 'mention', 'announcement', 'directMessage', 'playerNotGoing', 'emailFailed', 'due'] as const;
export type NotifyKind = (typeof notifyKindValues)[number];

export const notificationPrefValues = ['messages', 'directMessages', 'replies', 'mentions', 'polls', 'eventsNew', 'eventsChanged', 'reminders', 'documents', 'playerNotGoing', 'dues'] as const;
export type NotificationPref = (typeof notificationPrefValues)[number];

export const notifyChannelValues = ['messages', 'replies', 'team', 'polls', 'events', 'documents'] as const;
export type NotifyChannel = (typeof notifyChannelValues)[number];

/** Each Boot Camp Mix scheme's colors as they ship, by campColor, as '#RRGGBB' (#88): the theme editor's server check. */
export const CAMP_PALETTES: Readonly<Record<string, Readonly<Record<CampColor, string>>>> = {
  army: { page: '#474C2B', panel: '#575A3A', tabBar: '#3D4124', ink: '#1A1A18', shadow: '#1A1A18', text: '#F4EAD0', muted: '#D3CCAE', panelText: '#F4EAD0', panelMuted: '#D3CCAE', headerLettering: '#F4EAD0', mustard: '#FF7F66', balloon: '#F2C230', red: '#F2C230', blue: '#5FA3C8', green: '#9AD04A', orange: '#F5A040', purple: '#AD8CD6', unansweredTag: '#7E8160', answerRow: '#4C5130', toolsRow: '#4C5130', disabledIcon: '#8E9173', camoGround: '#3F4722', camoBig: '#2A3016', camoMid: '#7F7A48', camoSmall: '#14170B', ballChain: '#1A1A18' },
  dark: { page: '#000000', panel: '#151516', tabBar: '#000000', ink: '#1E1E20', shadow: '#2C2C30', text: '#FFFFFF', muted: '#A1A1A6', panelText: '#FFFFFF', panelMuted: '#A1A1A6', headerLettering: '#FFFFFF', mustard: '#F5F5F7', balloon: '#F5F5F7', red: '#FF6259', blue: '#62AEFF', green: '#5EDC7F', orange: '#FFB347', purple: '#B692FF', unansweredTag: '#38383B', answerRow: '#0C0C0D', toolsRow: '#0E0E0F', disabledIcon: '#5A5A5F', camoGround: '#0E0E0F', camoBig: '#000000', camoMid: '#242426', camoSmall: '#050505', ballChain: '#7C7C82' },
  light: { page: '#F2EBE0', panel: '#FFFFFF', tabBar: '#FFFFFF', ink: '#1A1A18', shadow: '#1A1A18', text: '#1A1A18', muted: '#5E584B', panelText: '#1A1A18', panelMuted: '#5E584B', headerLettering: '#1A1A18', mustard: '#EFBE2B', balloon: '#EFBE2B', red: '#D4432C', blue: '#5491B3', green: '#86B93B', orange: '#EE9230', purple: '#9A77BA', unansweredTag: '#DCD3C3', answerRow: '#FAEDB2', toolsRow: '#E6DCCB', disabledIcon: '#B2AB9B', camoGround: '#C7B787', camoBig: '#A69468', camoMid: '#E0D4AC', camoSmall: '#6E6143', ballChain: '#1A1A18' },
  sky: { page: '#BCD9F5', panel: '#FFFFFF', tabBar: '#FFFFFF', ink: '#0B1531', shadow: '#0B1531', text: '#0B1531', muted: '#34476E', panelText: '#0B1531', panelMuted: '#34476E', headerLettering: '#FFFFFF', mustard: '#F5C731', balloon: '#F5C731', red: '#F26A50', blue: '#4C90E2', green: '#7CC84E', orange: '#F5943A', purple: '#A98BEB', unansweredTag: '#E6F1FC', answerRow: '#D6E7FA', toolsRow: '#A9CBEE', disabledIcon: '#6F86AB', camoGround: '#2F5596', camoBig: '#1E3A70', camoMid: '#6390CC', camoSmall: '#0E1D42', ballChain: '#0B1531' },
  candypop: { page: '#17307F', panel: '#22409E', tabBar: '#0E1E54', ink: '#050B24', shadow: '#050B24', text: '#FFFFFF', muted: '#C9D3F2', panelText: '#FFFFFF', panelMuted: '#C9D3F2', headerLettering: '#FFFFFF', mustard: '#F4EAD0', balloon: '#4F93B9', red: '#F26A50', blue: '#6FC0FF', green: '#86D04F', orange: '#F79A3C', purple: '#C3A6FF', unansweredTag: '#4560B0', answerRow: '#13286A', toolsRow: '#1A3486', disabledIcon: '#7A8CC4', camoGround: '#1B3690', camoBig: '#112468', camoMid: '#2F52B8', camoSmall: '#070F33', ballChain: '#FFE240' },
  wildcat: { page: '#5E1224', panel: '#701C30', tabBar: '#0B0B0B', ink: '#0B0B0B', shadow: '#0B0B0B', text: '#FFFFFF', muted: '#CDD1D8', panelText: '#FFFFFF', panelMuted: '#CDD1D8', headerLettering: '#FFFFFF', mustard: '#C9CED6', balloon: '#C9CED6', red: '#EE4B37', blue: '#5FA8E0', green: '#86C94A', orange: '#F59A3A', purple: '#B08AE0', unansweredTag: '#8A5562', answerRow: '#5A1525', toolsRow: '#681A2E', disabledIcon: '#A88892', camoGround: '#55111F', camoBig: '#350A14', camoMid: '#8A2E42', camoSmall: '#0B0B0B', ballChain: '#C0C5CC' },
  purplegold: { page: '#461D7C', panel: '#55278F', tabBar: '#2E1157', ink: '#170730', shadow: '#170730', text: '#FFFFFF', muted: '#D5C6F0', panelText: '#FFFFFF', panelMuted: '#D5C6F0', headerLettering: '#FFFFFF', mustard: '#FDD023', balloon: '#FDD023', red: '#B08AE0', blue: '#5AA5EE', green: '#7FCB52', orange: '#F79A3C', purple: '#C7A6FF', unansweredTag: '#7A56AE', answerRow: '#481F7C', toolsRow: '#4E2287', disabledIcon: '#9A86C0', camoGround: '#3F1A72', camoBig: '#2A0F50', camoMid: '#6C3DB0', camoSmall: '#150628', ballChain: '#FDD023' },
  graphite: { page: '#23252A', panel: '#31343A', tabBar: '#191A1E', ink: '#0B0C0E', shadow: '#0B0C0E', text: '#F4F5F7', muted: '#A9AEB8', panelText: '#F4F5F7', panelMuted: '#A9AEB8', headerLettering: '#F4F5F7', mustard: '#7DB5FF', balloon: '#7DB5FF', red: '#FF6259', blue: '#4FD1D9', green: '#6FD67A', orange: '#FFB454', purple: '#C98BFF', unansweredTag: '#4A4E57', answerRow: '#2A2C31', toolsRow: '#2B2D33', disabledIcon: '#6C717C', camoGround: '#2A2C32', camoBig: '#1D1F23', camoMid: '#3D4048', camoSmall: '#121316', ballChain: '#8A909C' },
  navy: { page: '#101D3A', panel: '#2B3850', tabBar: '#08101F', ink: '#02060F', shadow: '#02060F', text: '#F2F6FF', muted: '#AFBACB', panelText: '#F2F6FF', panelMuted: '#AFBACB', headerLettering: '#F2F6FF', mustard: '#F2F5FA', balloon: '#F2F5FA', red: '#FF7F66', blue: '#5AA0E0', green: '#7CC84E', orange: '#F5943A', purple: '#A98BEB', unansweredTag: '#4A5670', answerRow: '#1A2742', toolsRow: '#22304A', disabledIcon: '#6B7790', camoGround: '#1C2840', camoBig: '#121A2C', camoMid: '#3A4760', camoSmall: '#060A14', ballChain: '#8E9AB4' },
  darkarmy: { page: '#0F2E1F', panel: '#183E2C', tabBar: '#081F14', ink: '#050D09', shadow: '#050D09', text: '#FFFFFF', muted: '#B5CFC0', panelText: '#FFFFFF', panelMuted: '#B5CFC0', headerLettering: '#FFFFFF', mustard: '#FFFFFF', balloon: '#FFFFFF', red: '#E5483A', blue: '#5BA8E0', green: '#8BDB5A', orange: '#F5A03A', purple: '#B794E8', unansweredTag: '#375A48', answerRow: '#0C2619', toolsRow: '#14382A', disabledIcon: '#6A897A', camoGround: '#133524', camoBig: '#0B2418', camoMid: '#28543D', camoSmall: '#05110B', ballChain: '#CFE3D6' },
  deserttan: { page: '#E4D6B4', panel: '#F4ECD8', tabBar: '#F4ECD8', ink: '#24231B', shadow: '#24231B', text: '#24231B', muted: '#615A45', panelText: '#24231B', panelMuted: '#615A45', headerLettering: '#24231B', mustard: '#A3A95A', balloon: '#A3A95A', red: '#C9452E', blue: '#5E9BBD', green: '#6DB33F', orange: '#E08A2E', purple: '#A07EBF', unansweredTag: '#D3C6A6', answerRow: '#E6E2C0', toolsRow: '#D8C9A5', disabledIcon: '#A39A80', camoGround: '#A8956A', camoBig: '#8A7A52', camoMid: '#C9B88C', camoSmall: '#5C5236', ballChain: '#24231B' },
  sugarrush: { page: '#FFF4EA', panel: '#FFFFFF', tabBar: '#FFFFFF', ink: '#2B1A4A', shadow: '#2B1A4A', text: '#2B1A4A', muted: '#6E5F87', panelText: '#2B1A4A', panelMuted: '#6E5F87', headerLettering: '#2B1A4A', mustard: '#FF8CC6', balloon: '#FF8CC6', red: '#F65E54', blue: '#35B0FF', green: '#5ED36A', orange: '#FF9A2E', purple: '#B58BFF', unansweredTag: '#EDE6F5', answerRow: '#FFF0F7', toolsRow: '#F5E1EE', disabledIcon: '#B6A9C9', camoGround: '#FFC4DD', camoBig: '#FF9FCB', camoMid: '#A9DCFF', camoSmall: '#FFE27D', ballChain: '#2B1A4A' },
};

/** The Boot Camp Mix schemes whose own header has no camouflage, the page's color under its dots (#117): their header lettering is checked against the page too. */
export const PLAIN_HEADER_SCHEMES: readonly string[] = ['dark', 'candypop', 'graphite'];

/** The special edition color schemes (#200): a super admin turns one on for a team for a while. Never a pick or a default. */
export const specialSchemeValues = ['uglysweatergreen'] as const;
export type SpecialScheme = (typeof specialSchemeValues)[number];

/** Where config/app.campThemes keeps a scheme's theme editor changes when that isn't under its stored value (#151), by stored value. */
export const CAMP_THEME_KEYS: Readonly<Record<string, string>> = {
  dark: 'noir',
  graphite: 'nightfall',
};

/** The theme editor's see-through colors (#135), each with what shows through it, in the order they're worked out. */
export const CAMP_SEE_THROUGH_OVER: Readonly<Record<string, CampColor>> = {
  panel: 'page',
  answerRow: 'panel',
  toolsRow: 'page',
  camoBig: 'camoGround',
  camoMid: 'camoGround',
  camoSmall: 'camoGround',
  mustard: 'page',
  balloon: 'page',
  red: 'page',
  blue: 'page',
  green: 'page',
  orange: 'page',
  purple: 'page',
  unansweredTag: 'panel',
  ballChain: 'page',
};

/** How each notification kind behaves (NOTIF-2): pushes at "Important only", its global switch, center, channel. */
export const NOTIFY_KINDS = {
  message: { important: false, pref: 'messages' as NotificationPref | null, center: false, channel: 'messages' as NotifyChannel },
  reply: { important: true, pref: 'replies' as NotificationPref | null, center: true, channel: 'replies' as NotifyChannel },
  addedToTeam: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  madeAdmin: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  guardianRequest: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  guardianApproved: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  playerAdded: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  contentReported: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  storageWarning: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  pollCreated: { important: false, pref: 'polls' as NotificationPref | null, center: true, channel: 'polls' as NotifyChannel },
  pollClosed: { important: false, pref: 'polls' as NotificationPref | null, center: true, channel: 'polls' as NotifyChannel },
  pollVoteReplaced: { important: true, pref: 'polls' as NotificationPref | null, center: true, channel: 'polls' as NotifyChannel },
  eventCreated: { important: false, pref: 'eventsNew' as NotificationPref | null, center: true, channel: 'events' as NotifyChannel },
  eventChanged: { important: true, pref: 'eventsChanged' as NotificationPref | null, center: true, channel: 'events' as NotifyChannel },
  eventReminder: { important: true, pref: 'reminders' as NotificationPref | null, center: true, channel: 'events' as NotifyChannel },
  documentAdded: { important: false, pref: 'documents' as NotificationPref | null, center: true, channel: 'documents' as NotifyChannel },
  mention: { important: true, pref: 'mentions' as NotificationPref | null, center: true, channel: 'replies' as NotifyChannel },
  announcement: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  directMessage: { important: true, pref: 'directMessages' as NotificationPref | null, center: false, channel: 'messages' as NotifyChannel },
  playerNotGoing: { important: true, pref: 'playerNotGoing' as NotificationPref | null, center: true, channel: 'events' as NotifyChannel },
  emailFailed: { important: true, pref: null as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
  due: { important: true, pref: 'dues' as NotificationPref | null, center: true, channel: 'team' as NotifyChannel },
} as const;

/** The words a team's language filter masks (SAFE-7), from shared/strong_language.json. */
export const STRONG_LANGUAGE: readonly string[] = [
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

/** The letters chat search reads as plain ones (CHAT-20), from shared/search_words.json. */
export const SEARCH_FOLDS: Readonly<Record<string, string>> = {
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

/** The words chat search skips (CHAT-20), from shared/search_words.json. */
export const SEARCH_STOP_WORDS: ReadonlySet<string> = new Set([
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
]);
