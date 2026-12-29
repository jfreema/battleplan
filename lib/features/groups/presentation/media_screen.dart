import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/widgets/confirm_dialog.dart';
import 'package:battleplan/core/widgets/cover_image.dart';
import 'package:battleplan/core/widgets/empty_state.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/core/widgets/viewer_zone.dart';
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/domain/media.dart';
import 'package:battleplan/features/groups/presentation/gumdrop_rows.dart';
import 'package:battleplan/features/groups/presentation/storage_widgets.dart';
import 'package:battleplan/features/notifications/domain/bell_target.dart';
import 'package:battleplan/features/notifications/notifications.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Team menu → Media at `/g/:groupId/media` (STORE-5), for team admins:
/// the storage meter, then every stored file largest first with a preview,
/// what it is and who added it, its size and date, and Delete after
/// confirming.
class MediaScreen extends ConsumerWidget {
  const new({required this.groupId, super.key});

  final GroupId groupId;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    MediaItem item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final group = ref.read(groupProvider(groupId)).value?.isGroup ?? false;
    final (title, body) = _deleteWording(l10n, item, group: group);
    final ok = await showConfirmDialog(
      context,
      title: title,
      message: body,
      // The verb and what goes (SPEC §7.5).
      confirmLabel: item.kind == MediaKind.chatPhoto && item.current != false
          ? l10n.deletePhotoAction
          : l10n.deleteFileAction,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    String done;
    try {
      await ref.read(mediaRepositoryProvider).delete(groupId, item.path);
      done = l10n.mediaDeleted;
    } on AppFailure catch (e) {
      done = e is PermissionDenied ? l10n.notAllowed : l10n.errorDeleteFile;
    }
    if (!context.mounted) return;
    showAppSnackBar(context, done);
    // Read the list again either way: what's stored is the server's to say.
    ref.invalidate(teamMediaProvider(groupId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(myMembershipProvider(groupId));
    final superAdmin = ref.watch(authUserProvider).value?.isSuperAdmin ?? false;
    final group = ref.watch(settledGroupProvider(groupId)).value;
    // Opened from Team settings, as usual; Admin settings, the storage
    // warning, and the admin panel say so when they open it (#14).
    final back = backLabelFrom(
      context,
      (group?.isGroup ?? false) ? l10n.groupSettings : l10n.teamSettings,
    );
    if (membership != null && !membership.isAdmin && !superAdmin) {
      return GumdropScaffold(
        maxWidth: 560,
        title: l10n.mediaMenu,
        backLabel: back,
        body: EmptyState(icon: AppIcons.media, message: l10n.notAllowed),
      );
    }
    final media = ref.watch(teamMediaProvider(groupId));
    final items = media.value?.items;

    final Widget content;
    if (items != null && items.isEmpty) {
      content = EmptyState(
        icon: AppIcons.media,
        message: (group?.isGroup ?? false)
            ? l10n.mediaEmptyGroup
            : l10n.mediaEmpty,
      );
    } else if (items != null) {
      content = RefreshIndicator(
        onRefresh: () => ref.refresh(teamMediaProvider(groupId).future),
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: Space.sm)
              .aboveSystemBar(context),
          itemCount: items.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, i) => _MediaRow(
            item: items[i],
            group: group?.isGroup ?? false,
            onDelete: () => unawaited(_delete(context, ref, items[i])),
          ),
        ),
      );
    } else if (media.hasError) {
      content = LoadError(
        onRetry: () => ref.invalidate(teamMediaProvider(groupId)),
      );
    } else {
      content = const SkeletonList();
    }

    // The app's frame, with its 20 px margins (#14, 2026-11-16; it had a
    // plain bar).
    return GumdropScaffold(
      maxWidth: 560,
      title: l10n.mediaMenu,
      backLabel: back,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  14,
                  Space.page,
                  Space.sm,
                ),
                // The team's live numbers, which drop within seconds of a
                // delete; the list's own until the team has loaded.
                // Seen here, a storage warning is done with (#222).
                child: ClearsBell(
                  target: group == null ? null : BellTarget.storage(groupId),
                  child: StorageMeter(
                    usedBytes:
                        group?.storageBytes ?? media.value?.storageBytes ?? 0,
                    quotaBytes:
                        group?.storageQuotaBytes ??
                        media.value?.storageQuotaBytes ??
                        0,
                  ),
                ),
              ),
              if (media.value?.truncated ?? false)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Text(
                    l10n.mediaTruncated,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              // Receipts only the ledger's owner and treasurers see
              // (LEDGER-4): how many, and their size, so the meter adds up.
              if (media.value case final m? when m.hiddenReceipts > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Text(
                    l10n.mediaHiddenReceipts(
                      m.hiddenReceipts,
                      formatBytes(m.hiddenReceiptBytes),
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              // The rows level with the title, 20 px in.
              Expanded(
                child: ListTileTheme.merge(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: Space.page,
                  ),
                  child: content,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One file: a preview (images) or an icon, what it is, size and date, and
/// Delete.
class _MediaRow extends ConsumerWidget {
  const new({required this.item, required this.onDelete, this.group = false});

  final MediaItem item;

  /// A group's: its logo is the group logo (TEAM-14).
  final bool group;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final label = mediaKindLabel(l10n, item, group: group);
    final url = item.isImage
        ? ref.watch(teamPhotoUrlProvider(item.path)).value
        : null;
    final date = item.createdAt == null
        ? null
        : MaterialLocalizations.of(context)
              .formatShortDate(ViewerZone.wallClock(context, item.createdAt!));
    final placeholder = Icon(
      item.isImage ? AppIcons.photo : AppIcons.file,
      color: scheme.onSurfaceVariant,
    );
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(Corners.chip),
        child: Container(
          width: 56,
          height: 56,
          color: scheme.surfaceContainerHigh,
          child: url == null
              ? placeholder
              : Image(
                  // Previews are small; don't decode a 2048 px photo.
                  image: CoverResizeImage.forBox(
                    NetworkImage(url),
                    logicalWidth: 56,
                    logicalHeight: 56,
                    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                  ),
                  fit: BoxFit.cover,
                  semanticLabel: label,
                  errorBuilder: (_, _, _) => placeholder,
                ),
        ),
      ),
      title: Text(label),
      subtitle: Text(
        date == null
            ? formatBytes(item.size)
            : l10n.mediaSizeDate(formatBytes(item.size), date),
      ),
      trailing: IconButton(
        tooltip: l10n.delete,
        icon: Icon(AppIcons.delete, color: scheme.error),
        onPressed: onDelete,
      ),
    );
  }
}

/// "Chat photo · Sam Rivera", "Team logo · Alex Kim", "Chat background", a document
/// ("Fall roster.pdf · Sam Rivera", or "Document" once its record is gone),
/// a receipt ("Receipt · Field rental", LEDGER-4), or "Unused file"
/// (STORE-5). A photo no message shows (say, from a send
/// that failed), or a logo or background the team no longer uses, says so.
String mediaKindLabel(
  AppLocalizations l10n,
  MediaItem item, {
  bool group = false,
}) => switch (item.kind) {
  MediaKind.chatPhoto when item.current == false =>
    l10n.mediaKindUnusedChatPhoto,
  MediaKind.chatPhoto => switch (item.authorName) {
    final name? when name.isNotEmpty => l10n.mediaKindChatPhoto(name),
    _ => l10n.mediaKindChatPhotoNoName,
  },
  MediaKind.logo => _addedBy(l10n, switch ((item.current == false, group)) {
    (true, true) => l10n.mediaKindOldLogoGroup,
    (true, false) => l10n.mediaKindOldLogo,
    (false, true) => l10n.mediaKindLogoGroup,
    (false, false) => l10n.mediaKindLogo,
  }, item.authorName),
  MediaKind.background => _addedBy(
    l10n,
    item.current == false
        ? l10n.mediaKindOldBackground
        : l10n.mediaKindBackground,
    item.authorName,
  ),
  MediaKind.document => switch ((item.documentName, item.authorName)) {
    (final doc?, final name?) when doc.isNotEmpty && name.isNotEmpty =>
      l10n.mediaKindDocumentNamed(doc, name),
    (final doc?, _) when doc.isNotEmpty => doc,
    _ => l10n.mediaKindDocument,
  },
  MediaKind.receipt => switch (item.entryTitle) {
    final title? when title.isNotEmpty && item.current != false =>
      l10n.mediaKindReceiptNamed(title),
    _ when item.current == false => l10n.mediaKindUnusedReceipt,
    _ => l10n.mediaKindReceipt,
  },
  MediaKind.other => l10n.mediaKindOther,
};

/// "Team logo · Alex Kim": who added the logo or background (STORE-5),
/// when the file says.
String _addedBy(AppLocalizations l10n, String label, String? name) =>
    name == null || name.isEmpty ? label : l10n.mediaKindAddedBy(label, name);

/// What deleting does, in the confirm dialog: a chat photo leaves its
/// message, and the logo or background resets (ARCH §6.11). A file nothing
/// shows gets the plain wording.
(String, String) _deleteWording(
  AppLocalizations l10n,
  MediaItem item, {
  bool group = false,
}) => switch (item.kind) {
  MediaKind.chatPhoto when item.current != false => (
    l10n.deleteMediaPhotoTitle,
    l10n.deleteMediaPhotoBody,
  ),
  MediaKind.logo when item.current != false => (
    group ? l10n.deleteMediaLogoTitleGroup : l10n.deleteMediaLogoTitle,
    group ? l10n.deleteMediaLogoBodyGroup : l10n.deleteMediaLogoBody,
  ),
  MediaKind.background when item.current != false => (
    l10n.deleteMediaBackgroundTitle,
    l10n.deleteMediaBackgroundBody,
  ),
  MediaKind.document => (
    l10n.deleteMediaDocumentTitle,
    l10n.deleteMediaDocumentBody,
  ),
  // It comes off its ledger line too (LEDGER-4).
  MediaKind.receipt when item.current != false => (
    l10n.deleteMediaReceiptTitle,
    l10n.deleteMediaReceiptBody,
  ),
  _ => (l10n.deleteMediaFileTitle, l10n.deleteMediaFileBody),
};
