import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'alarm_voice.dart';
import 'tts_setup.dart';

const String kBrandName = 'MCOPIA,.CO.LTD';
const String kDefaultHost = '192.168.1.160';
const String kDefaultPort = '8088';
const String kDefaultPath = '/';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const YangaeApp());
}

class YangaeApp extends StatelessWidget {
  const YangaeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kBrandName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2F6B4F),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0E1612),
      ),
      home: const SplashPage(),
    );
  }
}

class ConnectionSettings {
  const ConnectionSettings({
    required this.host,
    required this.port,
    required this.path,
    required this.autoStartOnBoot,
    required this.localAlarmVoice,
  });

  final String host;
  final String port;
  final String path;
  final bool autoStartOnBoot;
  final bool localAlarmVoice;

  String get apiOrigin {
    final h = host.trim();
    final p = port.trim().isEmpty ? kDefaultPort : port.trim();
    if (p == '80') return 'http://$h';
    return 'http://$h:$p';
  }

  String get baseUrl {
    final h = host.trim();
    final p = port.trim().isEmpty ? kDefaultPort : port.trim();
    var route = path.trim().isEmpty ? '/' : path.trim();
    if (!route.startsWith('/')) route = '/$route';
    if (p == '80') {
      return 'http://$h$route';
    }
    return 'http://$h:$p$route';
  }

  ConnectionSettings copyWith({
    String? host,
    String? port,
    String? path,
    bool? autoStartOnBoot,
    bool? localAlarmVoice,
  }) {
    return ConnectionSettings(
      host: host ?? this.host,
      port: port ?? this.port,
      path: path ?? this.path,
      autoStartOnBoot: autoStartOnBoot ?? this.autoStartOnBoot,
      localAlarmVoice: localAlarmVoice ?? this.localAlarmVoice,
    );
  }
}

class SettingsStore {
  static const hostKey = 'device_host';
  static const portKey = 'device_port';
  static const pathKey = 'device_path';
  static const autoStartKey = 'auto_start_on_boot';
  static const localVoiceKey = 'local_alarm_voice';

  static Future<ConnectionSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ConnectionSettings(
      host: prefs.getString(hostKey) ?? kDefaultHost,
      port: prefs.getString(portKey) ?? kDefaultPort,
      path: prefs.getString(pathKey) ?? kDefaultPath,
      autoStartOnBoot: prefs.getBool(autoStartKey) ?? true,
      localAlarmVoice: prefs.getBool(localVoiceKey) ?? true,
    );
  }

  static Future<void> save(ConnectionSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(hostKey, settings.host.trim());
    await prefs.setString(portKey, settings.port.trim());
    await prefs.setString(pathKey, settings.path.trim().isEmpty ? '/' : settings.path.trim());
    await prefs.setBool(autoStartKey, settings.autoStartOnBoot);
    await prefs.setBool(localVoiceKey, settings.localAlarmVoice);
  }
}

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _boot();
  }

  Future<void> _boot() async {
    final settings = await SettingsStore.load();
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            RemoteControlPage(settings: settings),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 450),
      ),
    );
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF163528),
              Color(0xFF0A100E),
            ],
          ),
        ),
        child: FadeTransition(
          opacity: _fade,
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                kBrandName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: Color(0xFFE8F3EA),
                ),
              ),
              SizedBox(height: 14),
              Text(
                '양액 원격 제어',
                style: TextStyle(
                  fontSize: 15,
                  color: Color(0xFF9BB5A3),
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RemoteControlPage extends StatefulWidget {
  const RemoteControlPage({super.key, required this.settings});

  final ConnectionSettings settings;

  @override
  State<RemoteControlPage> createState() => _RemoteControlPageState();
}

class _RemoteControlPageState extends State<RemoteControlPage> {
  late ConnectionSettings _settings;
  late final WebViewController _controller;
  AlarmVoiceMonitor? _alarmVoice;
  bool _loading = true;
  bool _chromeVisible = false;
  String? _error;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0E1612))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => _progress = progress / 100);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _loading = true;
              _error = null;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (!mounted) return;
            // Fonts, favicon, and other subresources must not replace the page.
            if (error.isForMainFrame == false) return;
            setState(() {
              _loading = false;
              _error =
                  '연결 실패: ${_settings.baseUrl}\n${error.description}';
            });
          },
        ),
      );
    _startAlarmVoice();
    _loadRemote();
  }

  Future<void> _startAlarmVoice() async {
    await _alarmVoice?.stop();
    _alarmVoice = AlarmVoiceMonitor(
      originUrl: _settings.apiOrigin,
      enabled: _settings.localAlarmVoice,
    );
    await _alarmVoice!.start();
  }

  @override
  void dispose() {
    _alarmVoice?.stop();
    super.dispose();
  }

  Future<void> _loadRemote() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _controller.loadRequest(Uri.parse(_settings.baseUrl));
  }

  Future<void> _openSettings() async {
    final updated = await showModalBottomSheet<ConnectionSettings>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF15201A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SettingsSheet(initial: _settings),
    );
    if (updated == null || !mounted) return;
    setState(() => _settings = updated);
    await SettingsStore.save(updated);
    _alarmVoice?.updateOrigin(updated.apiOrigin);
    _alarmVoice?.setEnabled(updated.localAlarmVoice);
    await _loadRemote();
  }

  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _chromeVisible
          ? AppBar(
              backgroundColor: const Color(0xFF122019),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    kBrandName,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    _settings.baseUrl,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF9BB5A3),
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: '전체화면',
                  onPressed: _toggleChrome,
                  icon: const Icon(Icons.fullscreen),
                ),
                IconButton(
                  tooltip: '새로고침',
                  onPressed: _loadRemote,
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  tooltip: '설정',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings),
                ),
              ],
            )
          : null,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                if (_error == null)
                  WebViewWidget(controller: _controller)
                else
                  _ErrorPane(
                    message: _error!,
                    onRetry: _loadRemote,
                    onSettings: _openSettings,
                  ),
                if (_loading)
                  LinearProgressIndicator(
                    value: _progress > 0 && _progress < 1 ? _progress : null,
                    minHeight: 2,
                    backgroundColor: Colors.transparent,
                  ),
              ],
            ),
          ),
          Material(
            color: const Color(0xFF122019),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: '설정',
                      onPressed: _openSettings,
                      icon: const Icon(Icons.settings),
                    ),
                    IconButton(
                      tooltip: '새로고침',
                      onPressed: _loadRemote,
                      icon: const Icon(Icons.refresh),
                    ),
                    Expanded(
                      child: Text(
                        _settings.baseUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF9BB5A3),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _chromeVisible ? '전체화면' : '상단 메뉴',
                      onPressed: _toggleChrome,
                      icon: Icon(
                        _chromeVisible
                            ? Icons.fullscreen
                            : Icons.fullscreen_exit,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorPane extends StatelessWidget {
  const _ErrorPane({
    required this.message,
    required this.onRetry,
    required this.onSettings,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 48, color: Color(0xFF9BB5A3)),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.45),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              children: [
                FilledButton(onPressed: onRetry, child: const Text('다시 연결')),
                OutlinedButton(
                  onPressed: onSettings,
                  child: const Text('설정'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key, required this.initial});

  final ConnectionSettings initial;

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final TextEditingController _path;
  late bool _autoStart;
  late bool _localVoice;
  String? _hostError;
  String? _portError;
  String? _pathError;
  KoreanTtsStatus? _ttsStatus;
  bool _ttsBusy = false;
  String? _ttsMessage;

  @override
  void initState() {
    super.initState();
    _host = TextEditingController(text: widget.initial.host);
    _port = TextEditingController(text: widget.initial.port);
    _path = TextEditingController(text: widget.initial.path);
    _autoStart = widget.initial.autoStartOnBoot;
    _localVoice = widget.initial.localAlarmVoice;
    _refreshTtsStatus();
  }

  Future<void> _refreshTtsStatus() async {
    final status = await TtsSetup.checkStatus();
    if (!mounted) return;
    setState(() => _ttsStatus = status);
  }

  Future<void> _installKoreanVoice() async {
    setState(() {
      _ttsBusy = true;
      _ttsMessage = '한국어 음성 설치 화면을 엽니다…';
    });
    final result = await TtsSetup.installKoreanVoice();
    if (!mounted) return;
    setState(() {
      _ttsBusy = false;
      if (result == 'opened') {
        _ttsMessage = '설치 화면에서 한국어(Korean)를 받아주세요. 끝나면 아래 새로고침을 누르세요.';
      } else if (result == 'store') {
        _ttsMessage = 'Google 텍스트 음성 변환 앱 페이지를 열었습니다.';
      } else if (result == 'unsupported') {
        _ttsMessage = '이 환경에서는 설치 화면을 열 수 없습니다.';
      } else {
        _ttsMessage = '설치 화면을 열지 못했습니다. TTS 설정/스토어 버튼을 사용해 보세요.';
      }
    });
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _path.dispose();
    super.dispose();
  }

  bool _validate() {
    final host = _host.text.trim();
    final port = _port.text.trim();
    final path = _path.text.trim();
    String? hostError;
    String? portError;
    String? pathError;

    if (host.isEmpty) {
      hostError = 'IP 또는 호스트를 입력하세요';
    } else if (!_looksLikeHost(host)) {
      hostError = '올바른 IP/호스트 형식이 아닙니다';
    }

    final portNum = int.tryParse(port);
    if (port.isEmpty) {
      portError = '포트를 입력하세요';
    } else if (portNum == null || portNum < 1 || portNum > 65535) {
      portError = '1~65535 사이 숫자여야 합니다';
    }

    if (path.isNotEmpty && path.contains('://')) {
      pathError = '경로만 입력하세요 (예: / 또는 /index.html)';
    }

    setState(() {
      _hostError = hostError;
      _portError = portError;
      _pathError = pathError;
    });
    return hostError == null && portError == null && pathError == null;
  }

  bool _looksLikeHost(String value) {
    final ipv4 = RegExp(r'^(\d{1,3}\.){3}\d{1,3}$');
    if (ipv4.hasMatch(value)) {
      return value.split('.').every((part) {
        final n = int.tryParse(part);
        return n != null && n >= 0 && n <= 255;
      });
    }
    return RegExp(r'^[A-Za-z0-9.-]+$').hasMatch(value);
  }

  void _save() {
    if (!_validate()) return;
    Navigator.of(context).pop(
      ConnectionSettings(
        host: _host.text.trim(),
        port: _port.text.trim(),
        path: _path.text.trim().isEmpty ? '/' : _path.text.trim(),
        autoStartOnBoot: _autoStart,
        localAlarmVoice: _localVoice,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '장치 연결 설정',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'IP, 경로, 포트를 저장합니다. 기본값은 192.168.1.160:8088 입니다.',
              style: TextStyle(color: Color(0xFF9BB5A3), fontSize: 13),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _host,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'IP / 호스트',
                hintText: kDefaultHost,
                errorText: _hostError,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _path,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: '경로',
                hintText: '/',
                errorText: _pathError,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _port,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '포트',
                hintText: kDefaultPort,
                errorText: _portError,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('부팅 시 자동 실행'),
              subtitle: const Text('안드로이드 부팅 후 전체화면으로 바로 실행'),
              value: _autoStart,
              onChanged: (value) => setState(() => _autoStart = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('앱에서 경보 음성'),
              subtitle: const Text('서버 음성 ON이고 경보 활성 시 휴대폰 TTS 재생'),
              value: _localVoice,
              onChanged: (value) => setState(() => _localVoice = value),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF101913),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF2A3B31)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _ttsStatus?.summary ?? '한국어 음성 상태 확인 중…',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (_ttsMessage != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _ttsMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF9BB5A3),
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  FilledButton.tonal(
                    onPressed: _ttsBusy ? null : _installKoreanVoice,
                    child: Text(_ttsBusy ? '여는 중…' : '한국어 음성 설치'),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _ttsBusy
                              ? null
                              : () async {
                                  await TtsSetup.openTtsSettings();
                                },
                          child: const Text('TTS 설정'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _ttsBusy ? null : _refreshTtsStatus,
                          child: const Text('상태 새로고침'),
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _ttsBusy
                        ? null
                        : () async {
                            await TtsSetup.openGoogleTtsStore();
                          },
                    child: const Text('Google TTS 앱 설치/업데이트'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _save,
              child: const Text('저장 후 연결'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                _host.text = kDefaultHost;
                _port.text = kDefaultPort;
                _path.text = kDefaultPath;
                setState(() {
                  _autoStart = true;
                  _localVoice = true;
                });
              },
              child: const Text('기본값으로 복원'),
            ),
          ],
        ),
      ),
    );
  }
}
