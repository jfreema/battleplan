import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/kill_switches.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether [which] lets the signed-in person go ahead right now (#206).
/// When a super admin has it turned off, says so, so nobody waits on what
/// the server refuses.
bool switchAllows(BuildContext context, WidgetRef ref, KillSwitch which) {
  if (!ref.read(switchedOffProvider(which))) return true;
  showAppSnackBar(
    context,
    switchedOffText(AppLocalizations.of(context), which),
  );
  return false;
}

/// Whether a file of [bytes] may be uploaded now: uploads aren't turned
/// off by a super admin (#206), and it fits the upload limit in platform
/// settings (ADMIN-7). When it may not, says why (with the limit), so
/// nobody waits on an upload the server refuses.
bool mayUpload(BuildContext context, WidgetRef ref, int bytes) {
  if (!switchAllows(context, ref, KillSwitch.uploads)) return false;
  final max = ref.read(maxUploadBytesProvider);
  if (bytes <= max) return true;
  showAppSnackBar(
    context,
    AppLocalizations.of(context)
        .documentTooBig(formatBytes(bytes), max ~/ (1024 * 1024)),
  );
  return false;
}
