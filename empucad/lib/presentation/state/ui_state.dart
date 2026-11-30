import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Groups collapsed in the object list. (Expanded is the default, so a new group opens by itself.)
class CollapsedGroupsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};
  void toggle(String id) => state = state.contains(id) ? (Set.of(state)..remove(id)) : {...state, id};
}

final collapsedGroupsProvider = NotifierProvider<CollapsedGroupsNotifier, Set<String>>(CollapsedGroupsNotifier.new);

final class SnapState {
  const SnapState({this.enabled = true, this.step = 1});
  final bool enabled;

  /// Grid step in mm.
  final double step;

  /// What nudging and snapping should use: the step, or 0 when snapping is off.
  double get effective => enabled ? step : 0;

  static const steps = <double>[0.1, 0.5, 1, 5, 10];
}

class SnapNotifier extends Notifier<SnapState> {
  @override
  SnapState build() => const SnapState();
  void toggle() => state = SnapState(enabled: !state.enabled, step: state.step);
  void setStep(double s) => state = SnapState(enabled: state.enabled, step: s);
}

final snapProvider = NotifierProvider<SnapNotifier, SnapState>(SnapNotifier.new);
