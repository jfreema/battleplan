import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/material_symbols.g.dart';
import 'package:material_ui/material_ui.dart';

/// Every icon the app uses, from Material Symbols Rounded (SPEC §7.3), so the
/// set stays the same on every platform. [Symbols] is the app's own, with
/// only the glyphs it names, from its own copy of the font (#129): name a
/// new one as `Symbols.<name>_rounded`, then run tools/make_app_icons.py.
abstract final class AppIcons {
  static const IconData chat = Symbols.chat_bubble_rounded;
  static const IconData schedule = Symbols.calendar_month_rounded;
  static const IconData documents = Symbols.folder_rounded;
  static const IconData notifications = Symbols.notifications_rounded;

  /// A row's or a card's options: three dots.
  static const IconData more = Symbols.more_horiz_rounded;

  /// A screen's options, at the top right: a hamburger, three lines.
  static const IconData menu = Symbols.menu_rounded;
  static const IconData expand = Symbols.expand_more_rounded;

  /// A small badge that says a picture opens full screen (the invite QR
  /// code, #16).
  static const IconData enlarge = Symbols.open_in_full_rounded;

  static const IconData settings = Symbols.settings_rounded;
  static const IconData signOut = Symbols.logout_rounded;
  static const IconData add = Symbols.add_rounded;
  static const IconData group = Symbols.groups_rounded;

  /// Teams, all my teams, the top of the app: the home tab and the links
  /// back to it. Not [group], the three people a team's Team tab has, so
  /// Teams and Team never look alike (#18, 2026-11-16).
  static const IconData teams = Symbols.home_rounded;
  static const IconData roster = Symbols.group_rounded;
  static const IconData invite = Symbols.person_add_rounded;
  static const IconData leave = Symbols.exit_to_app_rounded;
  static const IconData admin = Symbols.shield_person_rounded;
  static const IconData email = Symbols.mail_rounded;
  static const IconData visibility = Symbols.visibility_rounded;
  static const IconData visibilityOff = Symbols.visibility_off_rounded;
  static const IconData update = Symbols.system_update_rounded;
  static const IconData error = Symbols.error_rounded;
  static const IconData muted = Symbols.notifications_off_rounded;
  static const IconData qr = Symbols.qr_code_scanner_rounded;
  static const IconData check = Symbols.check_rounded;
  static const IconData edit = Symbols.edit_rounded;
  static const IconData close = Symbols.close_rounded;
  static const IconData send = Symbols.send_rounded;
  static const IconData share = Symbols.share_rounded;
  static const IconData download = Symbols.download_rounded;
  static const IconData photo = Symbols.photo_library_rounded;
  static const IconData camera = Symbols.photo_camera_rounded;
  static const IconData retry = Symbols.refresh_rounded;

  /// Reset for everyone: the team's color scheme (#73).
  static const IconData reset = Symbols.restart_alt_rounded;
  static const IconData addReaction = Symbols.add_reaction_rounded;
  static const IconData copy = Symbols.content_copy_rounded;
  static const IconData payments = Symbols.payments_rounded;

  /// Waive part of a share (#175): some of what's owed let go.
  static const IconData waivePart = Symbols.money_off_rounded;

  /// The team's ledger (#182): its pill on the Team card, and Add to
  /// ledger on a dues payment.
  static const IconData ledger = Symbols.account_balance_wallet_rounded;

  /// A ledger entry's receipt, and the clip on a row that has one.
  static const IconData receipt = Symbols.receipt_long_rounded;
  static const IconData attach = Symbols.attach_file_rounded;

  /// The ledger's Treasurers (#182).
  static const IconData treasurers = Symbols.manage_accounts_rounded;

  /// Dues Admins (DUES-6), the owner's, like Treasurers.
  static const IconData duesAdmins = Symbols.manage_accounts_rounded;
  static const IconData openInNew = Symbols.open_in_new_rounded;
  static const IconData reply = Symbols.reply_rounded;
  static const IconData delete = Symbols.delete_rounded;
  static const IconData arrowDown = Symbols.arrow_downward_rounded;
  static const IconData arrowUp = Symbols.arrow_upward_rounded;
  static const IconData report = Symbols.flag_rounded;
  static const IconData block = Symbols.block_rounded;
  static const IconData notificationsOn = Symbols.notifications_active_rounded;
  static const IconData markAllRead = Symbols.done_all_rounded;
  static const IconData addedToTeam = Symbols.group_add_rounded;
  static const IconData family = Symbols.family_restroom_rounded;
  static const IconData storage = Symbols.storage_rounded;

  /// The app someone opened (#169), on the Super Admin Panel: an iPhone or
  /// iPad, an Android phone or tablet, or a browser.
  static IconData appOn(DevicePlatform platform) => switch (platform) {
    DevicePlatform.ios => Symbols.phone_iphone_rounded,
    DevicePlatform.android => Symbols.phone_android_rounded,
    DevicePlatform.web => Symbols.web_rounded,
  };

  /// Versions in use (#169), on the Super Admin Panel's dashboard.
  static const IconData versions = Symbols.devices_rounded;
  static const IconData media = Symbols.perm_media_rounded;
  static const IconData file = Symbols.insert_drive_file_rounded;
  static const IconData poll = Symbols.poll_rounded;

  /// The most votes on a closed poll (POLL-2, #53), drawn filled.
  static const IconData trophy = Symbols.trophy_rounded;

  static const IconData event = Symbols.event_rounded;
  static const IconData reminder = Symbols.alarm_rounded;
  static const IconData document = Symbols.description_rounded;
  static const IconData pdf = Symbols.picture_as_pdf_rounded;
  static const IconData image = Symbols.image_rounded;
  static const IconData spreadsheet = Symbols.table_chart_rounded;
  static const IconData slides = Symbols.slideshow_rounded;
  static const IconData link = Symbols.link_rounded;

  /// Link settings' rows (INV-2, #16): how long the link works, and turning
  /// it off.
  static const IconData linkExpiry = Symbols.timer_rounded;
  static const IconData linkOff = Symbols.link_off_rounded;

  static const IconData upload = Symbols.upload_file_rounded;
  static const IconData pin = Symbols.push_pin_rounded;
  static const IconData openExternal = Symbols.open_in_new_rounded;
  static const IconData coffee = Symbols.coffee_rounded;
  static const IconData search = Symbols.search_rounded;

  /// The message box's smiley, which opens the emoji panel (#170), and the
  /// keyboard it turns into while the panel is in the keyboard's place.
  static const IconData emoji = Symbols.mood_rounded;
  static const IconData keyboard = Symbols.keyboard_rounded;

  /// The emoji panel's groups on its bar (#170); smileys are [emoji].
  static const IconData emojiAnimals = Symbols.pets_rounded;
  static const IconData emojiFood = Symbols.restaurant_rounded;
  static const IconData emojiActivities = Symbols.sports_soccer_rounded;
  static const IconData emojiTravel = Symbols.directions_car_rounded;
  static const IconData emojiObjects = Symbols.lightbulb_rounded;
  static const IconData emojiSymbols = Symbols.emoji_symbols_rounded;
  static const IconData emojiFlags = Symbols.flag_rounded;
  static const IconData sort = Symbols.sort_rounded;
  static const IconData info = Symbols.info_rounded;
  static const IconData warning = Symbols.warning_rounded;
  static const IconData dashboard = Symbols.dashboard_rounded;
  static const IconData person = Symbols.person_rounded;
  static const IconData profile = Symbols.account_circle_rounded;
  static const IconData colorScheme = Symbols.palette_rounded;

  /// A team's special edition theme (#208), in Admin settings' Look.
  static const IconData specialTheme = Symbols.auto_awesome_rounded;
  static const IconData history = Symbols.history_rounded;

  /// The Super Admin Panel's Backups, and backing a team up (#162).
  static const IconData backup = Symbols.backup_rounded;

  /// Restoring a team from one of its backups (#162).
  static const IconData restoreBackup = Symbols.settings_backup_restore_rounded;

  /// The Super Admin Panel's Plans (#205), which only super admins see.
  static const IconData plans = Symbols.workspace_premium_rounded;

  /// The Super Admin Panel's Kill switches (#206).
  static const IconData killSwitches = Symbols.power_settings_new_rounded;
  static const IconData tune = Symbols.tune_rounded;
  static const IconData back = Symbols.arrow_back_rounded;
  static const IconData suspend = Symbols.pause_circle_rounded;
  static const IconData expandLess = Symbols.expand_less_rounded;
  static const IconData archive = Symbols.archive_rounded;
  static const IconData unarchive = Symbols.unarchive_rounded;

  /// Making a team read-only from the Super Admin Panel (TEAM-9), and
  /// undoing it (#203): the panel's Archive hides a team instead.
  static const IconData readOnly = Symbols.edit_off_rounded;

  /// A super admin's tags on teams and people (#203).
  static const IconData tag = Symbols.sell_rounded;

  /// Start a new season (TEAM-16): a calendar going round again.
  static const IconData newSeason = Symbols.event_repeat_rounded;
  static const IconData key = Symbols.key_rounded;
  static const IconData homeScreen = Symbols.add_to_home_screen_rounded;
  static const IconData location = Symbols.location_on_rounded;

  /// Find places near me (#164): the arrow maps use for where you are.
  static const IconData nearMe = Symbols.near_me_rounded;

  /// An event's address, in a block of its own under the place (#163).
  static const IconData address = Symbols.map_rounded;
  static const IconData directions = Symbols.directions_rounded;
  static const IconData addToCalendar = Symbols.calendar_add_on_rounded;
  static const IconData calendarLink = Symbols.event_repeat_rounded;
  static const IconData repeat = Symbols.repeat_rounded;
  static const IconData time = Symbols.schedule_rounded;
  static const IconData timeZone = Symbols.language_rounded;
  static const IconData notes = Symbols.notes_rounded;

  /// A note on an answer (#198): under the person in Who's going, and on
  /// the schedule's cards when there are notes to read.
  static const IconData rsvpNote = Symbols.sticky_note_2_rounded;
  static const IconData duplicate = Symbols.content_copy_rounded;
  static const IconData cancelEvent = Symbols.event_busy_rounded;
  static const IconData rsvp = Symbols.how_to_reg_rounded;
  static const IconData filter = Symbols.filter_list_rounded;
  static const IconData chevronLeft = Symbols.chevron_left_rounded;
  static const IconData chevronRight = Symbols.chevron_right_rounded;

  /// Mentions and announcements (CHAT-14, CHAT-15).
  static const IconData mention = Symbols.alternate_email_rounded;

  /// Messages, the direct conversations (CHAT-19): an envelope, its own
  /// shape (#13, 2026-11-16). It was two speech bubbles, which looked like
  /// the Chat tab's bubble beside it in the team header.
  static const IconData directMessage = Symbols.mail_rounded;

  /// Start a direct conversation (CHAT-19).
  static const IconData newMessage = Symbols.edit_square_rounded;
  static const IconData announcement = Symbols.campaign_rounded;
  static const IconData unpin = Symbols.keep_off_rounded;

  /// Contact sharing (TEAM-10).
  static const IconData sms = Symbols.sms_rounded;
  static const IconData contactInfo = Symbols.contact_phone_rounded;

  /// Player details (PLAYER-12).
  static const IconData birthday = Symbols.cake_rounded;
  static const IconData call = Symbols.call_rounded;

  /// Event types (SCHED-1), next to their colors. A scrimmage has crossed
  /// swords: a practice battle against another team (#183).
  static const IconData game = Symbols.sports_score_rounded;
  static const IconData scrimmage = Symbols.swords_rounded;
  static const IconData practice = Symbols.directions_run_rounded;
  static const IconData meeting = Symbols.groups_rounded;
  static const IconData social = Symbols.celebration_rounded;

  /// Event assignments (SCHED-15): the row on an event, and each kind.
  static const IconData assignments = Symbols.assignment_ind_rounded;
  static const IconData snacks = Symbols.cookie_rounded;
  static const IconData drinks = Symbols.water_full_rounded;
  static const IconData scorekeeper = Symbols.scoreboard_rounded;
  static const IconData dj = Symbols.headphones_rounded;
  static const IconData assignmentOther = Symbols.task_alt_rounded;

  /// The coaches' plan for a practice or a game (SCHED-17).
  static const IconData eventPlan = Symbols.checklist_rounded;

  /// RSVP answers (SCHED-4).
  static const IconData going = Symbols.check_circle_rounded;
  static const IconData maybe = Symbols.help_rounded;
  static const IconData notGoing = Symbols.cancel_rounded;

  /// The icon for a sport (shown in the team switcher).
  static IconData sport(Sport sport) => switch (sport) {
    Sport.baseball || Sport.softball => Symbols.sports_baseball_rounded,
    Sport.basketball => Symbols.sports_basketball_rounded,
    Sport.football => Symbols.sports_football_rounded,
    Sport.hockey => Symbols.sports_hockey_rounded,
    Sport.lacrosse => Symbols.sports_rounded,
    Sport.soccer => Symbols.sports_soccer_rounded,
    Sport.volleyball => Symbols.sports_volleyball_rounded,
    Sport.other => Symbols.sports_rounded,
  };
  static const IconData cloudOff = Symbols.cloud_off_rounded;

  // Plays (BOARD-1 to BOARD-5): the board's tools. The Plays icon itself is
  // drawn (core/widgets/plays_icon.dart): no font has a coach's play.
  static const IconData toolMove = Symbols.pan_tool_rounded;
  static const IconData toolTeam = Symbols.person_rounded;
  static const IconData toolOpponent = Symbols.close_rounded;
  static const IconData toolBall = Symbols.sports_baseball_rounded;

  /// The ball tool's icon on [board]: its sport's ball (#87).
  static IconData toolBallOn(PlayBoard board) => switch (board) {
    PlayBoard.basketball => Symbols.sports_basketball_rounded,
    PlayBoard.soccer => Symbols.sports_soccer_rounded,
    PlayBoard.football => Symbols.sports_football_rounded,
    PlayBoard.volleyball => Symbols.sports_volleyball_rounded,
    PlayBoard.baseball || PlayBoard.blank => toolBall,
  };
  static const IconData toolRun = Symbols.north_east_rounded;
  static const IconData toolBlock = Symbols.vertical_align_top_rounded;
  static const IconData toolDraw = Symbols.gesture_rounded;
  static const IconData toolText = Symbols.text_fields_rounded;
  static const IconData toolErase = Symbols.ink_eraser_rounded;
  static const IconData undo = Symbols.undo_rounded;

  static const IconData redo = Symbols.redo_rounded;
  static const IconData stepBack = Symbols.skip_previous_rounded;
  static const IconData stepNext = Symbols.skip_next_rounded;
  static const IconData play = Symbols.play_arrow_rounded;
  static const IconData stop = Symbols.stop_rounded;
  static const IconData savedPlays = Symbols.folder_open_rounded;
  static const IconData save = Symbols.save_rounded;
}
