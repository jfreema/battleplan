import 'dart:async';
import 'dart:math' as math;

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/design/app_icons.dart';
import 'package:battleplan/core/design/gumdrop_colors.dart';
import 'package:battleplan/core/failure.dart';
import 'package:battleplan/core/ids.dart';
import 'package:battleplan/core/photo_location.dart';
import 'package:battleplan/core/services/service_providers.dart';
import 'package:battleplan/core/widgets/load_error.dart';
import 'package:battleplan/core/widgets/skeleton.dart';
import 'package:battleplan/core/widgets/snackbar.dart';
import 'package:battleplan/core/widgets/system_bar.dart';
import 'package:battleplan/features/admin/admin.dart' show mayUpload;
import 'package:battleplan/features/auth/application/providers.dart';
import 'package:battleplan/features/dues/domain/due.dart'
    show dayKey, parseDollars;
import 'package:battleplan/features/groups/application/providers.dart';
import 'package:battleplan/features/groups/groups.dart';
import 'package:battleplan/features/ledger/application/providers.dart';
import 'package:battleplan/features/ledger/domain/ledger.dart';
import 'package:battleplan/features/ledger/presentation/ledger_widgets.dart';
import 'package:battleplan/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Add entry at `/g/:groupId/ledger/new`, and Edit at
/// `/g/:groupId/ledger/:entryId/edit` (LEDGER-3), for the owner and Read
/// and write treasurers: Money in or Money out, the amount (1 cent to
/// $100,000), what it was for, a category, the day (today unless changed),
/// who paid or was paid, how, a note, and up to 5 receipts. Receipts go up
/// as they're picked, into the line's own folder; the line is saved with
/// Save. Picking Dues points to Add to ledger in Dues, so a payment isn't
/// counted twice. A line from Dues isn't edited here: its amount and day
/// are changed in Dues.
class LedgerEntryFormScreen extends ConsumerStatefulWidget {
  const new({required this.groupId, this.entryId, super.key});

  final GroupId groupId;

  /// The line being edited, or null for a new one.
  final String? entryId;

  @override
  ConsumerState<LedgerEntryFormScreen> createState() =>
      _LedgerEntryFormScreenState();
}

class _LedgerEntryFormScreenState extends ConsumerState<LedgerEntryFormScreen> {
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _party = TextEditingController();
  final _note = TextEditingController();

  /// A new line's ID, taken now, so its receipts have their folder before
  /// it's saved.
  late final String _id =
      widget.entryId ?? ref.read(ledgerRepositoryProvider).newEntryId();
  LedgerDirection _direction = LedgerDirection.moneyOut;
  LedgerCategory _category = LedgerCategory.other;
  LedgerMethod? _method;
  late String _day = dayKey(ref.read(clockProvider)());
  List<LedgerReceipt> _receipts = [];

  /// Receipts going up now.
  int _uploading = 0;
  bool _loaded = false;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.entryId != null;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _party.dispose();
    _note.dispose();
    super.dispose();
  }

  void _load(LedgerEntry e) {
    _loaded = true;
    _direction = e.direction;
    _amount.text = (e.amountCents / 100).toStringAsFixed(
      e.amountCents % 100 == 0 ? 0 : 2,
    );
    _title.text = e.title;
    _category = e.category;
    _day = e.occurredOn;
    _party.text = e.party;
    _method = e.method;
    _note.text = e.note;
    _receipts = [...e.receipts];
  }

  Future<void> _pickDay() async {
    final now = ref.read(clockProvider)();
    final initial = DateTime.tryParse(_day) ?? now;
    final first = DateTime(now.year - 10);
    final last = DateTime(now.year + 1, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(first) ? initial : first,
      lastDate: initial.isAfter(last) ? initial : last,
    );
    if (picked != null) setState(() => _day = dayKey(picked));
  }

  /// Room for more receipts on this line.
  int get _room => Limits.ledgerReceiptsMax - _receipts.length - _uploading;

  Future<void> _addReceipt(_ReceiptSource source) async {
    final l10n = AppLocalizations.of(context);
    if (_room <= 0) {
      showAppSnackBar(
        context,
        l10n.ledgerReceiptsFull(Limits.ledgerReceiptsMax),
      );
      return;
    }
    final picker = ref.read(photoPickerProvider);
    // Each picked file: its name, bytes, and type.
    final files = <({String name, Uint8List bytes, String type})>[];
    switch (source) {
      case _ReceiptSource.camera:
        final p = await picker.takeChatPhoto();
        if (p != null) {
          files.add((
            name: _photoName(p.contentType),
            bytes: p.bytes,
            type: p.contentType,
          ));
        }
      case _ReceiptSource.photos:
        for (final p in await picker.pickChatPhotos(
          limit: math.max(1, _room),
        )) {
          files.add((
            name: _photoName(p.contentType),
            bytes: p.bytes,
            type: p.contentType,
          ));
        }
      case _ReceiptSource.pdf:
        final f = await ref
            .read(fileChooserProvider)
            .pickFile(extensions: const ['pdf']);
        if (f == null || !mounted) return;
        if (!mayUpload(context, ref, f.size)) return;
        files.add((
          name: f.name,
          bytes: await f.readBytes(),
          type: receiptPdfType,
        ));
    }
    if (!mounted || files.isEmpty) return;
    final take = files.take(math.max(0, _room)).toList();
    if (take.length < files.length) {
      showAppSnackBar(
        context,
        l10n.ledgerReceiptsFull(Limits.ledgerReceiptsMax),
      );
    }
    for (final f in take) {
      if (!mayUpload(context, ref, f.bytes.length)) continue;
      unawaited(_upload(f.name, f.bytes, f.type));
    }
  }

  /// "receipt-1.jpg": a photo's name by its type, numbered on the line.
  String _photoName(String type) {
    final ext = switch (type) {
      'image/png' => 'png',
      'image/gif' => 'gif',
      'image/webp' => 'webp',
      'image/heic' => 'heic',
      'image/heif' => 'heif',
      _ => 'jpg',
    };
    final n = _receipts.length + _uploading + 1;
    return 'receipt-$n-${DateTime.now().millisecondsSinceEpoch}.$ext';
  }

  Future<void> _upload(String name, Uint8List bytes, String type) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _uploading++);
    try {
      final receipt = await ref
          .read(ledgerRepositoryProvider)
          .uploadReceipt(
            widget.groupId,
            _id,
            fileName: name,
            // A photo's location comes out before it goes up (Privacy
            // Policy); the picker already took it off.
            bytes: type == receiptPdfType ? bytes : stripPhotoLocation(bytes),
            contentType: type,
          );
      if (mounted) setState(() => _receipts = [..._receipts, receipt]);
    } on AppFailure catch (e) {
      if (!mounted) return;
      final full =
          ref.read(groupProvider(widget.groupId)).value?.storageFull ?? false;
      showAppSnackBar(
        context,
        e is PermissionDenied && full
            ? l10n.storageFullMessage
            : l10n.ledgerReceiptFailed,
      );
    } finally {
      if (mounted) setState(() => _uploading--);
    }
  }

  Future<void> _save(LedgerEntry? editing) async {
    final l10n = AppLocalizations.of(context);
    if (_isEdit && editing == null) return;
    final cents = parseDollars(_amount.text, max: Limits.ledgerAmountMaxCents);
    final error = cents == null
        ? l10n.ledgerAmountInvalid
        : _title.text.trim().isEmpty
        ? l10n.ledgerTitleRequired
        : _uploading > 0
        ? l10n.ledgerReceiptsUploading
        : null;
    setState(() => _error = error);
    if (error != null || cents == null) return;
    final uid = ref.read(authUserProvider).value?.uid;
    if (uid == null) return;
    final entry = LedgerEntry(
      id: _id,
      groupId: widget.groupId,
      direction: _direction,
      amountCents: cents,
      occurredOn: _day,
      title: _title.text,
      note: _note.text,
      category: _category,
      party: _party.text,
      method: _method,
      receipts: _receipts,
    );
    setState(() => _saving = true);
    final repo = ref.read(ledgerRepositoryProvider);
    try {
      if (_isEdit) {
        await repo.edit(entry, by: UserId(uid));
      } else {
        await repo.add(entry, by: UserId(uid));
      }
      if (!mounted) return;
      showAppSnackBar(context, _isEdit ? l10n.ledgerSaved : l10n.ledgerAdded);
      context.pop();
    } on AppFailure {
      if (mounted) setState(() => _error = l10n.ledgerSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final word = ref.watch(duesWordProvider(widget.groupId));
    final c = GumdropColors.of(context);
    final canWrite = ref.watch(canWriteLedgerProvider(widget.groupId));
    final editingAsync = _isEdit
        ? ref.watch(ledgerEntryProvider(widget.entryId!))
        : null;
    final editing = editingAsync?.value;
    if (editing != null && !_loaded) _load(editing);
    final title = _isEdit ? l10n.ledgerEdit : l10n.ledgerAdd;
    final back = _isEdit ? editing?.title : l10n.ledgerTitle;
    // Nothing to save on the edit route until the line loads, and a line
    // from Dues, one removed, or one from another team isn't edited here.
    final cannot =
        _isEdit &&
        (editing == null ||
            editing.fromDues ||
            editing.removed ||
            editing.groupId != widget.groupId);
    if (!canWrite || cannot) {
      final Widget body;
      if (_isEdit && editingAsync != null && !editingAsync.hasValue) {
        body = editingAsync.hasError
            ? LoadError(
                onRetry: () =>
                    ref.invalidate(ledgerEntryProvider(widget.entryId!)),
              )
            : const SkeletonList();
      } else {
        body = Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            editing == null && _isEdit ? l10n.ledgerEntryGone : l10n.notAllowed,
            style: ledgerMuted(c),
          ),
        );
      }
      return GumdropScaffold(
        maxWidth: 560,
        title: title,
        backLabel: back,
        body: body,
      );
    }

    final isIn = _direction == LedgerDirection.moneyIn;
    return GumdropScaffold(
      maxWidth: 560,
      title: title,
      backLabel: back,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              20,
              6,
              20,
              32,
            ).aboveSystemBar(context),
            children: [
              SegmentedButton<LedgerDirection>(
                segments: [
                  ButtonSegment(
                    value: LedgerDirection.moneyIn,
                    label: Text(l10n.ledgerMoneyIn),
                  ),
                  ButtonSegment(
                    value: LedgerDirection.moneyOut,
                    label: Text(l10n.ledgerMoneyOut),
                  ),
                ],
                selected: {_direction},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _direction = s.first),
              ),
              const SizedBox(height: 16),
              LabeledField(
                label: l10n.ledgerFieldAmount,
                child: TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,$]')),
                  ],
                  style: gumdropFieldText(context),
                  decoration: gumdropField(hint: l10n.ledgerFieldAmountHint),
                ),
              ),
              const SizedBox(height: 8),
              LabeledField(
                label: l10n.ledgerFieldTitle,
                child: TextField(
                  controller: _title,
                  maxLength: Limits.ledgerTitleMax,
                  textCapitalization: TextCapitalization.sentences,
                  style: gumdropFieldText(context),
                  decoration: gumdropField(
                    hint: isIn
                        ? l10n.ledgerFieldTitleHintIn
                        : l10n.ledgerFieldTitleHintOut,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              LabeledField(
                label: l10n.ledgerFieldCategory,
                child: DropdownButtonFormField<LedgerCategory>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: gumdropField(),
                  style: gumdropFieldText(context),
                  items: [
                    for (final cat in LedgerCategory.values)
                      DropdownMenuItem(
                        value: cat,
                        child: Text(ledgerCategoryName(l10n, cat, word: word)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
              ),
              // Dues come in through Add to ledger, linked to their payment.
              if (_category == LedgerCategory.dues)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.ledgerDuesHint(word),
                    style: ledgerMuted(c).copyWith(fontSize: 16),
                  ),
                ),
              const SizedBox(height: 12),
              PageRows(
                children: [
                  PageRow(
                    icon: AppIcons.schedule,
                    title: l10n.ledgerFieldDate,
                    subtitle: ledgerDay(l10n, _day),
                    onTap: () => unawaited(_pickDay()),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LabeledField(
                label: isIn ? l10n.ledgerFieldFrom : l10n.ledgerFieldTo,
                child: TextField(
                  controller: _party,
                  maxLength: Limits.ledgerPartyMax,
                  textCapitalization: TextCapitalization.words,
                  style: gumdropFieldText(context),
                  decoration: gumdropField(hint: l10n.ledgerFieldOptional),
                ),
              ),
              const SizedBox(height: 8),
              LabeledField(
                label: l10n.ledgerFieldMethod,
                child: DropdownButtonFormField<LedgerMethod?>(
                  initialValue: _method,
                  isExpanded: true,
                  decoration: gumdropField(),
                  style: gumdropFieldText(context),
                  items: [
                    DropdownMenuItem(child: Text(l10n.ledgerMethodNone)),
                    for (final m in LedgerMethod.values)
                      DropdownMenuItem(
                        value: m,
                        child: Text(ledgerMethodName(l10n, m)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _method = v),
                ),
              ),
              const SizedBox(height: 12),
              LabeledField(
                label: l10n.ledgerFieldNote,
                child: TextField(
                  controller: _note,
                  maxLength: Limits.ledgerNoteMax,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  style: gumdropFieldText(context),
                  decoration: gumdropField(hint: l10n.ledgerFieldOptional),
                ),
              ),
              const SizedBox(height: 8),
              SectionLabel(l10n.ledgerReceipts),
              for (final r in _receipts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(r.isPdf ? AppIcons.pdf : AppIcons.photo),
                  title: Text(
                    r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(formatBytes(r.sizeBytes)),
                  trailing: IconButton(
                    tooltip: l10n.ledgerReceiptRemove,
                    icon: const Icon(AppIcons.close),
                    onPressed: () => setState(
                      () => _receipts = [
                        for (final x in _receipts)
                          if (x.path != r.path) x,
                      ],
                    ),
                  ),
                ),
              if (_uploading > 0)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  title: Text(l10n.ledgerReceiptUploading),
                ),
              if (_room > 0)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (ref.watch(photoPickerProvider).canUseCamera)
                      OutlinedButton.icon(
                        onPressed: () =>
                            unawaited(_addReceipt(_ReceiptSource.camera)),
                        icon: const Icon(AppIcons.camera),
                        label: Text(l10n.ledgerReceiptCamera),
                      ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          unawaited(_addReceipt(_ReceiptSource.photos)),
                      icon: const Icon(AppIcons.photo),
                      label: Text(l10n.ledgerReceiptPhoto),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          unawaited(_addReceipt(_ReceiptSource.pdf)),
                      icon: const Icon(AppIcons.pdf),
                      label: Text(l10n.ledgerReceiptPdf),
                    ),
                  ],
                ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.ledgerReceiptsHelp(Limits.ledgerReceiptsMax),
                  style: ledgerMuted(c).copyWith(fontSize: 16),
                ),
              ),
              if (_error case final e?) ...[
                const SizedBox(height: 12),
                Text(e, style: TextStyle(color: c.cherry.text)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : () => unawaited(_save(editing)),
                child: Text(_isEdit ? l10n.save : l10n.ledgerAdd),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where a receipt comes from.
enum _ReceiptSource { camera, photos, pdf }
