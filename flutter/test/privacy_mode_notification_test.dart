import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android shows a toast when entering or exiting privacy mode succeeds',
      () {
    for (final text in ['Enter privacy mode', 'Exit privacy mode']) {
      expect(
          shouldShowPrivacyModeToast('custom-nocancel', text, isAndroid: true),
          isTrue);
      expect(
          shouldShowPrivacyModeToast('custom-nocancel', text, isAndroid: false),
          isFalse);
    }
  });

  test('Android keeps dialogs for privacy mode errors and peer exit', () {
    for (final text in ['Failed to turn off', 'Peer exit']) {
      expect(shouldShowPrivacyModeToast('custom-error', text, isAndroid: true),
          isFalse);
    }
  });
}
