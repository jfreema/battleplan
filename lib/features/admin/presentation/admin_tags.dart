import 'dart:async';

import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/tokens.dart';
import 'package:battleplan/core/widgets/card_dialog.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/features/admin/application/providers.dart';
import 'package:battleplan/features/admin/domain/admin.dart';
import 'package:battleplan/features/admin/presentation/admin_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

// Tags in the Super Admin Panel (#203, ADMIN-18; the owner, 2026-12-20:
// "for both teams and users allow me to add tags to users and teams to sort
// them by."): short words a super admin puts on teams and people, to sort
// and filter the lists by. Only super admins see them, and the server keeps
// them apart from the team and the person (teamTags, userTags).

/// [text] as the server keeps a tag: runs of spaces made one, trimmed.
/// Null when nothing is left, or it's longer than [adminTagLengthMax].
String? normalizeTag(String text) {
  final t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty || t.length > adminTagLengthMax) return null;
  return t;
}

/// The tags of a row or a page, each a small label; with [onDeleted],
/// each has an X that takes it off. [oneLine], for a table's cell (#204),
/// keeps them on one line, each shortened to fit, with all of them said
/// in full on hover.
class AdminTagChips extends StatelessWidget {
  const new({
    required this.tags,
    this.onDeleted,
    this.oneLine = false,
    super.key,
  });

  final List<String> tags;
  final ValueChanged<String>? onDeleted;
  final bool oneLine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (oneLine) {
      if (tags.isEmpty) return const SizedBox.shrink();
      return Tooltip(
        message: tags.join(', '),
        child: Row(
          children: [
            for (final (i, t) in tags.indexed) ...[
              if (i > 0) const SizedBox(width: Space.xs),
              Flexible(
                child: StatusChip(label: t, color: scheme.secondary),
              ),
            ],
          ],
        ),
      );
    }
    return Wrap(
      spacing: Space.xs,
      runSpacing: Space.xs,
      children: [
        for (final t in tags)
          if (onDeleted case final remove?)
            InputChip(
              label: Text(t),
              onDeleted: () => remove(t),
              deleteButtonTooltipMessage: l10n.adminRemoveTagNamed(t),
            )
          else
            StatusChip(label: t, color: scheme.secondary),
      ],
    );
  }
}

/// Asks for a tag to add to [count] teams or people of [kind]: typed, or
/// one already in use, picked from under the box. Returns it as the server
/// keeps it, or null for Cancel.
Future<String?> askTag(
  BuildContext context, {
  required AdminTagKind kind,
  required int count,
}) => showCardDialog<String>(
  context: context,
  builder: (_) => _AddTagDialog(kind: kind, count: count),
);

class _AddTagDialog extends ConsumerStatefulWidget {
  const new({required this.kind, required this.count});

  final AdminTagKind kind;
  final int count;

  @override
  ConsumerState<_AddTagDialog> createState() => _AddTagDialogState();
}

class _AddTagDialogState extends ConsumerState<_AddTagDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit([String? picked]) {
    final tag = normalizeTag(picked ?? _text.text);
    if (tag != null) Navigator.of(context).pop(tag);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final typed = _text.text.trim().toLowerCase();
    // The tags in use that start with what's typed, as suggestions.
    final inUse = [
      for (final t
          in ref.watch(adminTagsProvider(widget.kind)).value ??
              const <AdminTag>[])
        if (typed.isEmpty || t.tag.toLowerCase().startsWith(typed)) t.tag,
    ];
    return AlertDialog(
      title: Text(l10n.adminAddTagTitle(widget.count)),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _text,
              autofocus: true,
              maxLength: adminTagLengthMax,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: l10n.adminNewTag,
                hintText: l10n.adminNewTagHint,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            if (inUse.isNotEmpty) ...[
              const SizedBox(height: Space.sm),
              Text(
                l10n.adminTagInUse,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: [
                  for (final t in inUse)
                    ActionChip(label: Text(t), onPressed: () => _submit(t)),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: normalizeTag(_text.text) == null ? null : _submit,
          child: Text(l10n.adminAddTag),
        ),
      ],
    );
  }
}

/// Asks which of [tags] to take off [count] teams or people. Returns it,
/// or null for Cancel.
Future<String?> askTagToRemove(
  BuildContext context, {
  required List<String> tags,
  required int count,
}) => showCardDialog<String>(
  context: context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminRemoveTagTitle(count)),
      content: SizedBox(
        width: 400,
        child: Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            for (final t in tags)
              ActionChip(
                avatar: const Icon(AppIcons.close, size: 18),
                label: Text(t),
                tooltip: l10n.adminRemoveTagNamed(t),
                onPressed: () => Navigator.of(context).pop(t),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  },
);

/// The lists' tag filter (#203): Any tag, or one of the tags in use, with
/// how many have it.
class AdminTagFilter extends ConsumerWidget {
  const new({
    required this.kind,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final AdminTagKind kind;

  /// The tag filtered by, or null for any.
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tags = ref.watch(adminTagsProvider(kind)).value ?? const [];
    final current = value;
    // '' is Any tag: a menu item's value can't be null.
    return PopupMenuButton<String>(
      tooltip: l10n.adminTagFilter,
      initialValue: current ?? '',
      onSelected: (v) => onChanged(v.isEmpty ? null : v),
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text(l10n.adminAnyTag)),
        for (final t in tags)
          PopupMenuItem(value: t.tag, child: Text('${t.tag} (${t.count})')),
      ],
      child: IgnorePointer(
        child: FilterChip(
          avatar: const Icon(AppIcons.tag, size: 18),
          label: Text(
            current == null
                ? l10n.adminTagFilter
                : l10n.adminTagFilterOn(current),
          ),
          selected: current != null,
          showCheckmark: false,
          onSelected: (_) {},
        ),
      ),
    );
  }
}

/// A team's or a person's Tags on their page (#203): each tag, with an X
/// to take it off, and Add tag. Each change is saved, and audited, at once.
class AdminTagsCard extends ConsumerWidget {
  const new({
    required this.kind,
    required this.id,
    required this.tags,
    required this.onChanged,
    super.key,
  });

  final AdminTagKind kind;

  /// The team's id or the person's uid.
  final String id;
  final List<String> tags;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    Future<void> edit({String? add, String? remove}) async {
      final ok = await runAdminAction(
        context,
        () => ref
            .read(adminRepositoryProvider)
            .editTags(kind, [id], add: [?add], remove: [?remove]),
      );
      if (!ok) return;
      ref.invalidate(adminTagsProvider(kind));
      onChanged();
    }

    Future<void> add() async {
      if (tags.length >= adminTagsPerItemMax) {
        showAppSnackBar(context, l10n.adminTooManyTags(adminTagsPerItemMax));
        return;
      }
      final tag = await askTag(context, kind: kind, count: 1);
      if (tag != null && context.mounted) await edit(add: tag);
    }

    return AdminSectionCard(
      title: l10n.adminTags,
      children: [
        Text(l10n.adminTagsHelp, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: Space.sm),
        if (tags.isEmpty)
          Text(l10n.adminNoTags)
        else
          AdminTagChips(
            tags: tags,
            onDeleted: (t) => unawaited(edit(remove: t)),
          ),
        const SizedBox(height: Space.sm),
        OutlinedButton.icon(
          onPressed: () => unawaited(add()),
          icon: const Icon(AppIcons.tag),
          label: Text(l10n.adminAddTag),
        ),
      ],
    );
  }
}
