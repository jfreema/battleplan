import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

// Actions on many rows at once in the Super Admin Panel's lists: the teams
// checked (#203) and the people checked (the owner, 2026-12-21: "add
// checkboxes next to usernames in the super admin users page. similar to
// how it was done for teams."). Each list has its own actions; these are
// the parts they share: the bar they sit in, going through the rows one at
// a time with a dialog that counts them off, saying how it went, and
// splitting ids into the batches the server takes in one call.

/// The bar over a list whose rows can be checked: Select all (Clear once
/// they're all checked), and once one is, "2 selected", [actions], and
/// Clear while only some are.
class AdminBulkBar extends StatelessWidget {
  const new({
    required this.count,
    required this.allSelected,
    required this.onToggleAll,
    required this.onClear,
    required this.actions,
    super.key,
  });

  /// How many rows are checked.
  final int count;

  /// Whether every row loaded is checked.
  final bool allSelected;
  final VoidCallback onToggleAll;
  final VoidCallback onClear;

  /// What can be done with the rows checked, shown once one is.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            onPressed: onToggleAll,
            icon: Icon(allSelected ? AppIcons.close : AppIcons.check),
            label: Text(
              allSelected ? l10n.adminClearSelection : l10n.adminSelectAll,
            ),
          ),
          if (count > 0) ...[
            Text(
              l10n.adminSelectedCount(count),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            ...actions,
            if (!allSelected)
              TextButton(
                onPressed: onClear,
                child: Text(l10n.adminClearSelection),
              ),
          ],
        ],
      ),
    );
  }
}

/// [items] in batches the server takes in one call (#203): at most
/// [adminTagTargetsMax] each.
Iterable<List<T>> adminBatches<T>(List<T> items) sync* {
  for (var i = 0; i < items.length; i += adminTagTargetsMax) {
    yield items.sublist(
      i,
      i + adminTagTargetsMax > items.length
          ? items.length
          : i + adminTagTargetsMax,
    );
  }
}

/// Runs [action] on each of [items] in turn under a dialog that counts
/// them off ("1 of 2"), and returns those it worked for, in order. One
/// that fails doesn't stop the rest.
Future<List<T>> runAdminEach<T>(
  BuildContext context,
  List<T> items,
  Future<void> Function(T) action,
) async {
  final progress = ValueNotifier<int>(0);
  final worked = <T>[];
  // showDialog puts the dialog on the root navigator.
  final navigator = Navigator.of(context, rootNavigator: true);
  final dialog = showCardDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: ValueListenableBuilder<int>(
          valueListenable: progress,
          builder: (context, done, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: items.isEmpty ? null : done / items.length,
              ),
              const SizedBox(height: Space.md),
              Text(
                AppLocalizations.of(context).adminWorking(done, items.length),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    for (final item in items) {
      try {
        await action(item);
        worked.add(item);
      } on AppFailure {
        // Named in the report afterward.
      }
      progress.value++;
    }
  } finally {
    navigator.pop();
    await dialog;
    progress.dispose();
  }
  return worked;
}

/// Says how a bulk action on [items] went: [done] with how many worked,
/// then the names of any that didn't ("1 didn't work: Thunder"), and then
/// [extra], when there's more to say.
void reportAdminEach<T>(
  BuildContext context, {
  required List<T> items,
  required List<T> worked,
  required String Function(T) name,
  required String Function(int) done,
  String? extra,
}) {
  final l10n = AppLocalizations.of(context);
  final failed = [
    for (final item in items)
      if (!worked.contains(item)) name(item),
  ];
  showAppSnackBar(
    context,
    [
      if (worked.isNotEmpty) done(worked.length),
      if (failed.isNotEmpty)
        l10n.adminTeamsFailed(failed.length, failed.join(', ')),
      ?extra,
    ].join(' '),
  );
}
