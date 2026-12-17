import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_yangae/alarm_voice.dart';
import 'package:flutter_yangae/main.dart';

void main() {
  test('brand and default connection', () {
    expect(kBrandName, 'MCOPIA,.CO.LTD');
    const settings = ConnectionSettings(
      host: kDefaultHost,
      port: kDefaultPort,
      path: kDefaultPath,
      autoStartOnBoot: true,
      localAlarmVoice: true,
    );
    expect(settings.baseUrl, 'http://192.168.1.160/');
    expect(settings.apiOrigin, 'http://192.168.1.160');
  });

  test('alarm script matches Pi wording for EC fault', () {
    final script = buildScript(
      'long',
      {'ec': -5.47, 'ph': 5.4},
      {'ec': 2.2, 'ph': 5.4},
    );
    expect(script.contains('이씨'), isTrue);
    expect(script.contains('센서'), isTrue);
  });
}
