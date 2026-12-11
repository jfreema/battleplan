import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/links.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/camp_app_bar.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown when this build is older than Remote Config's
/// `min_supported_version` (ARCH §9): nothing else in the app opens until
/// it's updated, so its one button, Update, goes where the newer app is
/// (#186; before it the screen only said to update, and an Android user had
/// to find BattlePlan in Google Play alone).
///
/// - **Android:** BattlePlan's listing in the Google Play app
///   ([LinkService.googlePlayApp]), and the listing's web page
///   ([LinkService.googlePlayListing]) on a phone where nothing opens that.
/// - **iPhone and iPad:** the App Store listing
///   ([LinkService.appStoreListing]), which iOS opens in the App Store.
/// - **The web:** the page loads again, which is the update there.
///
/// Both stores list only the prod app, so a dev build's button goes to that
/// listing too.
class UpdateRequiredScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: CampAppBar(title: Text(l10n.updateRequiredTitle)),
      body: EmptyState(
        icon: AppIcons.update,
        message: l10n.updateRequiredBody,
        actionLabel: l10n.updateRequiredAction,
        onAction: _update(context, ref),
      ),
    );
  }

  /// What Update does here, or null where there's no newer app to go to (a
  /// computer's own build, which only development runs), and so no button.
  VoidCallback? _update(BuildContext context, WidgetRef ref) {
    final browser = ref.watch(browserInfoProvider);
    if (browser.isWeb) return browser.reload;
    final l10n = AppLocalizations.of(context);
    // Where the newer app is, in the order to try, and what to say when
    // nothing on the phone opens any of them.
    final (List<Uri> stores, String failed) = switch (defaultTargetPlatform) {
      TargetPlatform.android => (
        [LinkService.googlePlayApp, LinkService.googlePlayListing],
        l10n.updateRequiredPlayFailed,
      ),
      TargetPlatform.iOS => (
        [LinkService.appStoreListing],
        l10n.updateRequiredAppStoreFailed,
      ),
      _ => (const [], ''),
    };
    if (stores.isEmpty) return null;
    return () => unawaited(_openStore(context, ref, stores, failed));
  }

  /// Opens the first of [stores] the phone can, and says [failed] when it
  /// can open none, so the button never does nothing.
  Future<void> _openStore(
    BuildContext context,
    WidgetRef ref,
    List<Uri> stores,
    String failed,
  ) async {
    final links = ref.read(linkOpenerProvider);
    for (final store in stores) {
      if (await links.open(store)) return;
    }
    if (context.mounted) showAppSnackBar(context, failed);
  }
}
