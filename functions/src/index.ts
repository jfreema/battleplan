// Exports only, no logic (ARCH §6.4).
import { setGlobalOptions } from 'firebase-functions/v2';
import { runtimeServiceAccount } from './shared/project.js';

// Every function runs as functions-runtime@<project>, which holds only what
// the functions use (ARCH §6.9, #5). A new Google API, or a secret read by
// hand rather than declared, needs its role added in
// tools/setup_functions_service_account.sh, run again in dev and prod.
setGlobalOptions({ region: 'us-central1', maxInstances: 10, serviceAccount: runtimeServiceAccount() });

export {
  deleteAccount,
  ensureUserProfile,
  recordSignInMethodChange,
  signOutEverywhere,
} from './accounts/handlers.js';
export { onUserUpdated } from './accounts/triggers.js';
export { auditDocumentDeleted, auditEventDeleted } from './audit/triggers.js';
export { admin } from './admin/handlers.js';
export { backups, backupTeams } from './backups/handlers.js';
export { importDocuments, importEvents, importMessages } from './imports/handlers.js';
export { calendarFeed, setCalendarLink } from './calendar/handlers.js';
export { siteScheme } from './site/handlers.js';
export { answerFromNotification, answerPage, answersWaiting, emailRsvpReminder } from './answers/handlers.js';
export {
  addMemberByEmail,
  archiveGroup,
  convertToTeam,
  createGroup,
  deleteGroup,
  deleteTeamMedia,
  leaveGroup,
  listTeamMedia,
  memberAccountContact,
  removeMember,
  resendSetupEmail,
  resetColorSchemes,
  setTeamSpecialScheme,
  startNewSeason,
  transferOwnership,
  updateGroupMember,
} from './teams/handlers.js';
export {
  dailyCleanup,
  finishTeamDeletions,
  onGroupFileAdded,
  onGroupFileRemoved,
  onGroupUpdated,
  sweepTeamFiles,
} from './teams/triggers.js';
export { deleteMessage, hideMessage, openDirectChat, pinMessage, remindUnseen } from './chat/handlers.js';
export { onDocumentCreated, onDocumentDeleted } from './documents/triggers.js';
export { deleteDue, remindDue, saveDue, setDuesAdmin } from './dues/handlers.js';
export { setLedgerAccess } from './ledger/handlers.js';
export { onDueChargeWritten, onLedgerEntryWritten } from './ledger/triggers.js';
export { reportContent, resolveReport } from './safety/handlers.js';
export { onMessageCreated, onMessageUpdated } from './chat/triggers.js';
export {
  getInvitePreview,
  getTeamInvite,
  invites,
  joinPage,
  listEmailInvites,
  redeemInvite,
  resendEmailInvite,
  resetGroupInvite,
  revokeGroupInvite,
  revokeInvite,
  sendEmailInvites,
  updateGroupInvite,
} from './invites/handlers.js';
export { retryNotifications } from './notify/jobs.js';
export { logClientError } from './ops/handlers.js';
export { pester, tick } from './ops/jobs.js';
export { closePoll, votePollForPlayers } from './polls/handlers.js';
export { onPollVoteWritten } from './polls/triggers.js';
export { placeAddress, repostEvent, saveEventSeries } from './schedule/handlers.js';
export { onEventWritten, onRsvpNoteWritten, onRsvpWritten } from './schedule/triggers.js';
export {
  addPlayers,
  claimPlayer,
  inviteGuardian,
  proposePlayer,
  removeGuardian,
  removePlayer,
  resolvePendingPlayer,
  resolvePlayerClaim,
  setGuardianTitle,
} from './players/handlers.js';
export { onPlayerUpdated } from './players/triggers.js';
