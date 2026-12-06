import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sync_providers.dart';

/// Runs an automatic (schedule-checked) sync when the signed-in area opens and on every resume. No timers.
class SyncLifecycleTrigger extends ConsumerStatefulWidget {
  const SyncLifecycleTrigger({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SyncLifecycleTrigger> createState() => _SyncLifecycleTriggerState();
}

class _SyncLifecycleTriggerState extends ConsumerState<SyncLifecycleTrigger> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  void _sync() {
    if (mounted) ref.read(syncControllerProvider.notifier).sync();
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
