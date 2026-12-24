import 'package:flutter/services.dart';

class RemoteScreenOrientation {
  bool _overridden = false;

  Future<void> landscape() {
    _overridden = true;
    return SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> rotate(Size screenSize) {
    _overridden = true;
    return SystemChrome.setPreferredOrientations(
      screenSize.width > screenSize.height
          ? const [DeviceOrientation.portraitUp]
          : const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ],
    );
  }

  Future<void> reset() async {
    if (!_overridden) return;
    _overridden = false;
    await SystemChrome.setPreferredOrientations(const []);
  }
}
