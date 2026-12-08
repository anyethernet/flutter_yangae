import 'dart:async';
import 'dart:convert';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

/// Polls yangae state and speaks Korean alarm lines on the phone,
/// mirroring the Pi `alarm_audio.build_script` wording.
class AlarmVoiceMonitor {
  AlarmVoiceMonitor({
    required this.originUrl,
    this.enabled = true,
    this.pollInterval = const Duration(seconds: 2),
    this.repeatGap = const Duration(milliseconds: 1500),
  });

  String originUrl;
  bool enabled;
  final Duration pollInterval;
  final Duration repeatGap;

  final FlutterTts _tts = FlutterTts();
  Timer? _timer;
  bool _running = false;
  bool _speaking = false;
  String _lastScript = '';
  DateTime _lastSpokenAt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> start() async {
    await _tts.setLanguage('ko-KR');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1.0);
    await _preferFemaleKoreanVoice();
    await _tts.awaitSpeakCompletion(true);
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) => _tick());
    unawaited(_tick());
  }

  /// Prefer a female Korean system voice (matches Pi `ko-KR-SunHiNeural` style).
  Future<void> _preferFemaleKoreanVoice() async {
    try {
      final raw = await _tts.getVoices;
      if (raw is! List) {
        await _tts.setPitch(1.08);
        return;
      }

      final koVoices = <Map<dynamic, dynamic>>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final locale = '${item['locale'] ?? ''}'.toLowerCase();
        if (locale.startsWith('ko')) koVoices.add(item);
      }

      Map<dynamic, dynamic>? pick;
      for (final voice in koVoices) {
        final name = '${voice['name'] ?? ''}'.toLowerCase();
        final gender = '${voice['gender'] ?? ''}'.toLowerCase();
        final femaleHint = gender.contains('female') ||
            name.contains('female') ||
            name.contains('#female') ||
            name.contains('woman') ||
            name.contains('sunhi') ||
            name.contains('-ism-') || // Google TTS Korean female
            name.contains('kof') ||
            name.contains('neural2-c');
        final maleHint = (gender.contains('male') && !gender.contains('female')) ||
            (name.contains('male') && !name.contains('female')) ||
            name.contains('-kob-') || // common Google Korean male
            name.contains('kom');
        if (femaleHint && !maleHint) {
          pick = voice;
          break;
        }
      }

      // If no explicit female tag, avoid clearly male voices.
      if (pick == null) {
        for (final voice in koVoices) {
          final name = '${voice['name'] ?? ''}'.toLowerCase();
          final gender = '${voice['gender'] ?? ''}'.toLowerCase();
          final male = gender == 'male' ||
              (name.contains('male') && !name.contains('female')) ||
              name.contains('-kob-');
          if (!male) {
            pick = voice;
            break;
          }
        }
      }
      pick ??= koVoices.isNotEmpty ? koVoices.first : null;

      if (pick != null) {
        await _tts.setVoice({
          'name': '${pick['name']}',
          'locale': '${pick['locale'] ?? 'ko-KR'}',
        });
        await _tts.setPitch(1.0);
      } else {
        await _tts.setPitch(1.08);
      }
    } catch (_) {
      await _tts.setPitch(1.08);
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    await _tts.stop();
    _speaking = false;
    _lastScript = '';
  }

  void updateOrigin(String origin) {
    originUrl = origin;
  }

  void setEnabled(bool value) {
    enabled = value;
    if (!value) {
      unawaited(_tts.stop());
      _speaking = false;
      _lastScript = '';
    }
  }

  Future<void> _tick() async {
    if (!enabled || _running) return;
    _running = true;
    try {
      final script = await _fetchScript();
      if (script == null || script.isEmpty) {
        if (_speaking) {
          await _tts.stop();
          _speaking = false;
        }
        _lastScript = '';
        return;
      }

      final now = DateTime.now();
      final same = script == _lastScript;
      final cooled = now.difference(_lastSpokenAt) >= repeatGap;
      if (_speaking) return;
      if (same && !cooled) return;

      _speaking = true;
      _lastScript = script;
      _lastSpokenAt = now;
      await _tts.speak(script);
      _speaking = false;
      _lastSpokenAt = DateTime.now();
    } catch (_) {
      // Network blips are ignored; next poll retries.
    } finally {
      _running = false;
    }
  }

  Future<String?> _fetchScript() async {
    final base = originUrl.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/api/yangae/state');
    final res = await http.get(uri).timeout(const Duration(seconds: 4));
    if (res.statusCode != 200) return null;

    final data = jsonDecode(res.body);
    if (data is! Map) return null;

    final alarmOut = (data['alarm_output'] as Map?) ?? const {};
    final dose = (data['dose_alarm'] as Map?) ?? const {};
    final voiceOn = alarmOut['voice'] != false && dose['use_voice'] != false;
    if (!voiceOn) return null;

    final fieldAuto = data['field_auto'] == true;
    final silenced = dose['silenced'] == true || !fieldAuto;
    if (silenced) return null;

    final ecDose = _asInt(dose['ec']) > 0;
    final phDose = _asInt(dose['ph']) > 0;
    final alarms = (data['alarm_text'] as List?) ?? const [];
    final alarmed = ecDose || phDose || alarms.isNotEmpty;
    if (!alarmed) return null;

    final sensors = (data['sensors'] as Map?) ?? const {};
    final setpoints = (data['setpoints'] as Map?) ?? const {};
    final pattern = _pattern(ecDose: ecDose, phDose: phDose, alarms: alarms);
    return buildScript(pattern, sensors, setpoints);
  }

  static String _pattern({
    required bool ecDose,
    required bool phDose,
    required List alarms,
  }) {
    if (ecDose && phDose) return 'both';
    if (phDose) return 'short';
    if (ecDose) return 'long';
    // Generic sensor / limit alarms without dose flags.
    final names = alarms
        .map((a) => a is Map ? '${a['name'] ?? ''}' : '$a')
        .join(' ');
    if (names.contains('EC') && names.contains('pH')) return 'both';
    if (names.contains('pH')) return 'short';
    if (names.contains('EC')) return 'long';
    return 'problem';
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}

String _fmt(Object? value) {
  final v = double.tryParse('$value');
  if (v == null || v.isNaN || v.isInfinite) return '알 수 없음';
  if (v < -200) return '센서 이상';
  final rounded = (v * 10).round() / 10.0;
  if (rounded < 0) return '마이너스 ${(-rounded).toStringAsFixed(1)}';
  return rounded.toStringAsFixed(1);
}

bool _ecFault(Object? value) {
  final v = double.tryParse('$value');
  return v == null || v <= 0.1;
}

bool _phFault(Object? value) {
  final v = double.tryParse('$value');
  return v == null || v <= 0.0;
}

String buildScript(String pattern, Map sensors, Map setpoints) {
  final ec = _fmt(sensors['ec']);
  final ph = _fmt(sensors['ph']);
  final ecSet = _fmt(setpoints['ec']);
  final phSet = _fmt(setpoints['ph']);
  final ecFault = _ecFault(sensors['ec']);
  final phFault = _phFault(sensors['ph']);

  if (pattern == 'short') {
    if (phFault) {
      return '피에치 센서 고장이 의심됩니다. 현재 값은 $ph 입니다. 센서와 배선을 확인해 주세요.';
    }
    return '피에치 경보가 발생했습니다. 현재 값은 $ph, 목표는 $phSet 입니다.';
  }
  if (pattern == 'both') {
    if (ecFault && phFault) {
      return '이씨와 피에치 센서 고장이 의심됩니다. 이씨 현재 $ec, 피에치 현재 $ph. 센서와 배선을 확인해 주세요.';
    }
    if (ecFault) {
      return '이씨 센서 고장이 의심됩니다. 현재 값은 $ec 입니다. 피에치도 함께 경보입니다. 현재 $ph, 목표 $phSet.';
    }
    if (phFault) {
      return '피에치 센서 고장이 의심됩니다. 현재 값은 $ph 입니다. 이씨도 함께 경보입니다. 현재 $ec, 목표 $ecSet.';
    }
    return '이씨와 피에치 경보가 동시에 발생했습니다. 이씨 현재 $ec, 목표 $ecSet. 피에치 현재 $ph, 목표 $phSet 입니다.';
  }
  if (pattern == 'long') {
    if (ecFault && phFault) {
      return '이씨와 피에치 센서 고장이 의심됩니다. 이씨 현재 $ec, 피에치 현재 $ph. 센서와 배선을 확인해 주세요.';
    }
    if (ecFault) {
      return '이씨 센서 고장이 의심됩니다. 현재 값은 $ec 입니다. 센서와 배선을 확인해 주세요.';
    }
    return '이씨 경보가 발생했습니다. 현재 값은 $ec, 목표는 $ecSet 입니다.';
  }
  if (ecFault || phFault) {
    final parts = <String>[];
    if (ecFault) parts.add('이씨 $ec');
    if (phFault) parts.add('피에치 $ph');
    return '센서 고장이 의심됩니다. ${parts.join(', ')}. 센서와 배선을 확인해 주세요.';
  }
  return '문제가 발생했습니다. 이씨 $ec, 피에치 $ph. 장비를 확인해 주세요.';
}
