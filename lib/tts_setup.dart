import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

class KoreanTtsStatus {
  const KoreanTtsStatus({
    required this.hasKorean,
    required this.hasFemale,
    required this.voices,
  });

  final bool hasKorean;
  final bool hasFemale;
  final List<String> voices;

  String get summary {
    if (!hasKorean) return '한국어 음성 미설치';
    if (hasFemale) return '한국어 여성 음성 사용 가능';
    return '한국어 음성 있음 (여성 음성 미확인)';
  }
}

class TtsSetup {
  static const _channel = MethodChannel('co.mcopia.flutter_yangae/tts');

  static Future<KoreanTtsStatus> checkStatus() async {
    final tts = FlutterTts();
    await tts.setLanguage('ko-KR');
    final raw = await tts.getVoices;
    final names = <String>[];
    var hasKorean = false;
    var hasFemale = false;

    if (raw is List) {
      for (final item in raw) {
        if (item is! Map) continue;
        final locale = '${item['locale'] ?? ''}'.toLowerCase();
        final name = '${item['name'] ?? ''}';
        final gender = '${item['gender'] ?? ''}'.toLowerCase();
        if (!locale.startsWith('ko')) continue;
        hasKorean = true;
        names.add(name.isEmpty ? locale : name);
        final lower = name.toLowerCase();
        if (gender.contains('female') ||
            lower.contains('female') ||
            lower.contains('#female') ||
            lower.contains('woman') ||
            lower.contains('sunhi') ||
            lower.contains('-ism-') ||
            lower.contains('kof')) {
          hasFemale = true;
        }
      }
    }

    // Some devices report language support without listing voice maps.
    if (!hasKorean) {
      final langs = await tts.getLanguages;
      if (langs is List) {
        hasKorean = langs.any((l) => '$l'.toLowerCase().startsWith('ko'));
      }
    }

    return KoreanTtsStatus(
      hasKorean: hasKorean,
      hasFemale: hasFemale,
      voices: names,
    );
  }

  /// Opens Android TTS language-data installer / settings.
  static Future<String> installKoreanVoice() async {
    try {
      final result = await _channel.invokeMethod<String>('installKoreanTts');
      return result ?? 'failed';
    } on PlatformException {
      return 'failed';
    } on MissingPluginException {
      return 'unsupported';
    }
  }

  static Future<bool> openTtsSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openTtsSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openGoogleTtsStore() async {
    try {
      return await _channel.invokeMethod<bool>('openGoogleTtsStore') ?? false;
    } catch (_) {
      return false;
    }
  }
}
