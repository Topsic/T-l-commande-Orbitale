import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Dernier `padStatus` reçu du PC (`no_driver`, `failed`), ou `null`.
final padStatusProvider = NotifierProvider<PadStatusNotifier, String?>(
  PadStatusNotifier.new,
);

class PadStatusNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void report(String state) => this.state = state;

  void clear() => state = null;
}
