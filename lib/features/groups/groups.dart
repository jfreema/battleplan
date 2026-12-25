/// The groups feature's public widgets (ARCH §5.2 rule 7). Other features
/// import this file, never groups' presentation/ files.
library;

export 'presentation/chat_bubble_colors.dart' show chatBubbleColor;
export 'presentation/create_team_screen.dart' show sportName;
export 'presentation/gumdrop_rows.dart'
    show
        BackLabel,
        CardHeading,
        GumdropScaffold,
        LabeledField,
        PageHeading,
        PageList,
        PageListRow,
        PageRow,
        PageRows,
        PageTitle,
        SectionLabel,
        SettingsCard,
        SettingsPanel,
        SettingsRow,
        TopLevelBar,
        backLabelFrom,
        gumdropField,
        gumdropFieldText,
        openerLabel,
        switchRowTitle,
        upButton,
        upFrom;
export 'presentation/invite_banner.dart'
    show InviteBanner, InviteBannerOn, inviteCodeFromReturn;
export 'presentation/read_only_page.dart' show ReadOnlyPage;
export 'presentation/results_screen.dart'
    show AddResultsScreen, ResultSection, describeAddProblem;
export 'presentation/roster_screen.dart' show MemberCard, roleBadge, whoLabel;
export 'presentation/storage_widgets.dart'
    show StorageMeter, changeStorageQuota, formatBytes, showStorageFull;
export 'presentation/team_feature_gate.dart' show TeamFeatureGate;
export 'presentation/team_setup_card.dart'
    show TeamSetupCard, TeamSetupCardSlot, closeTeamSetup;
