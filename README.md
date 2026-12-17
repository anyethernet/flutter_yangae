# flutter_yangae

MCOPIA 양액 원격 제어 Android 앱입니다.

## 기능
- 시작 스플래시: `MCOPIA,.CO.LTD`
- 기본 접속: `http://192.168.1.160:80/`
- 설정에서 **IP / 경로 / 포트** 저장
- **부팅 시 자동 실행** (전체화면)
- WebView로 장치 화면 표시·터치 제어
- **앱 경보 음성**: 서버 경보+음성 ON 시 휴대폰 TTS로 한국어 안내
- **한국어 음성 설치**: 설정에서 시스템 TTS 한국어 데이터/여성 음성 설치 화면 열기
- 앱 아이콘 포함

## APK 다운로드

최신 APK는 GitHub Releases에서 받을 수 있습니다.

- 릴리스 페이지: https://github.com/anyethernet/flutter_yangae/releases
- 직접 다운로드(최신 `v1.0.1`): https://github.com/anyethernet/flutter_yangae/releases/download/v1.0.1/app-release.apk

Android에서 위 APK를 설치하면 됩니다. (알 수 없는 출처 설치 허용 필요)

### 한국어 여성 음성이 안 나올 때
1. 앱 설정 → **한국어 음성 설치**
2. 목록에서 **Korean / 한국어** 다운로드
3. 필요 시 **Google TTS 앱 설치/업데이트**
4. **상태 새로고침** 후 경보 음성 확인

## 실행 / 빌드

Samba(`P:\`)에서는 Android 빌드가 실패할 수 있어 로컬 복사를 권장합니다.

```bash
cd C:\src\flutter_yangae
flutter pub get
flutter run
flutter build apk --release
```

## 설정
하단 바 **톱니** 아이콘:
- IP / 호스트
- 경로
- 포트
- 부팅 시 자동 실행
- 앱에서 경보 음성
