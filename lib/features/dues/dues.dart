/// The dues feature's public parts (ARCH §5.2 rule 7). Other features
/// import this file, never dues' presentation/ files.
library;

export 'presentation/dues_admins_screen.dart' show DuesAdminsScreen;
export 'presentation/dues_people_screen.dart' show DuesPeopleScreen;
export 'presentation/dues_screen.dart'
    show
        DueDetailScreen,
        DuesManageScreen,
        DuesPreviewScreen,
        DuesScreen,
        NewDueScreen;
// The dues tags as pills and in words (#175), for the Super Admin Panel's
// Dues tags (#176), which draws them as everyone sees them.
// Money and days as Dues write them, for the ledger (#182) too.
export 'presentation/dues_widgets.dart'
    show
        DueTagPill,
        dueTagLook,
        dueTagName,
        duesDay,
        formatDues,
        shippedDueTagName,
        tagOnDark;
