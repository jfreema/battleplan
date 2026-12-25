import 'dart:async';

import 'package:battleplan/features/notifications/application/bell_clearer.dart';
import 'package:battleplan/features/notifications/domain/bell_target.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Clears [target] from the bell once [child] is on screen (NOTIF-11,
/// #222). Goes around what a page shows once it has loaded, never around
/// its spinner or "not found", so opening something that isn't there
/// doesn't count as having seen it. A page that keeps one shape while it
/// loads gives null until it has.
class ClearsBell extends ConsumerStatefulWidget {
  const new({required this.target, required this.child, super.key});

  final BellTarget? target;
  final Widget child;

  @override
  ConsumerState<ClearsBell> createState() => _ClearsBellState();
}

class _ClearsBellState extends ConsumerState<ClearsBell> {
  @override
  void initState() {
    super.initState();
    _clear();
  }

  /// The same page showing something else now, such as another team.
  @override
  void didUpdateWidget(ClearsBell old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) _clear();
  }

  void _clear() {
    final target = widget.target;
    if (target == null) return;
    unawaited(ref.read(bellClearerProvider).clear(target));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
