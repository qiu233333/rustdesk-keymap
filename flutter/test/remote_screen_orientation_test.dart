import 'package:flutter/services.dart';
import 'package:flutter_hbb/mobile/remote_screen_orientation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late RemoteScreenOrientation orientation;
  late List<dynamic> requests;

  setUp(() {
    orientation = RemoteScreenOrientation();
    requests = [];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        requests.add(call.arguments);
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('a portrait session can force landscape in either direction', () async {
    await orientation.rotate(const Size(1080, 2400));
    expect(requests, [
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    ]);
  });

  test('a landscape session can return to portrait', () async {
    await orientation.rotate(const Size(2400, 1080));
    expect(requests, [
      ['DeviceOrientation.portraitUp'],
    ]);
  });

  test('only manually rotated sessions restore system orientation on exit',
      () async {
    await orientation.reset();
    expect(requests, isEmpty);

    await orientation.rotate(const Size(1080, 2400));
    await orientation.reset();
    expect(requests.last, isEmpty);
    expect(requests, hasLength(2));
  });
}
