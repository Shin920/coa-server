# COA 발행 — 사내 서버

회의록(https://172.16.50.53:8443/)과 같은 방식으로, 회의록 서버 PC에서 COA 발행 페이지를 사내망 전체에 내보냅니다.

- 주소: **https://172.16.50.53:8447/**
- 회사 유선 랜과 사내 와이파이에서만 열립니다(방화벽 규칙이 사설망 주소만 허용).
- 페이지는 브라우저 안에서만 처리합니다. 올린 파일·서명 이미지·설정은 **각자 브라우저**에 저장되고 서버로 전송되지 않습니다
  (다른 사람과 공유되지 않으며, 브라우저 데이터를 지우면 함께 지워집니다).
- 처음 열 때 경고 화면('비공개 연결이 아닙니다' 등)이 나오면 고급 → '172.16.50.53(으)로 이동'을 누르세요(자체 서명 인증서).

## 172.16.50.53 포트 사용 현황 (2026-12-18 전체 스캔)

| 포트 | 프로그램 |
|---|---|
| 3000 (http) | 명함대장 |
| 8443 (https) | 회의록 |
| 8444 (https) | 법인카드 대시보드 (법인카드 도우미) |
| 8445 (https) | irecipe 시딩 관리 |
| 8446 (https) | SBS 단가 플랫폼 |
| **8447 (https)** | **COA 발행 (이 서버)** |
| 22 / 3389 / 1433 / 7680 | SSH / 원격 데스크톱 / SQL Server / Windows 업데이트 배달 최적화 |

## 설치 (172.16.50.53 PC에서)

1. 이 폴더(`coa-server`)를 통째로 그 PC에 복사합니다. 예: `C:\coa-server`
2. 관리자 PowerShell에서:

   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\coa-server\install.ps1
   ```

   - Python(회의록 서버가 쓰는 것)을 찾아 부팅 시 자동 시작 작업('COA Server', SYSTEM 계정)을 등록하고 바로 띄웁니다.
   - 방화벽 인바운드 TCP 8447를 사설망 주소(10/8, 172.16/12, 192.168/16)에서만 엽니다.
   - 다른 포트: `-Port 9000` / 제거: `-Uninstall`

설치 없이 시험만: `start.bat` 더블클릭(창을 닫으면 꺼짐).

## 파일

| 파일 | 내용 |
|---|---|
| `public/index.html` | COA 발행 페이지(COA_발행_UIUX_개선판.html) |
| `server.py` | 정적 파일 HTTPS 서버, 표준 라이브러리만 사용 |
| `cert.pem`, `key.pem` | 172.16.50.53용 자체 서명 인증서(3년, 2029-12 만료). 없으면 HTTP로 뜸. **저장소에는 넣지 않음** |
| `install.ps1` | 방화벽 + 자동 시작 등록 |

## 인증서

비밀키가 저장소에 올라가지 않도록 `*.pem`은 `.gitignore`로 뺐습니다. 운영 중인 인증서는 서버 PC의 `C:\coa-server`에 있습니다.
새로 만들 때(Git Bash의 openssl):

```bash
openssl req -x509 -newkey rsa:2048 -nodes -days 1095 -keyout key.pem -out cert.pem \
  -subj "/CN=172.16.50.53/O=coa self-signed" \
  -addext "subjectAltName=IP:172.16.50.53,DNS:localhost,IP:127.0.0.1"
```

## 운영

- 서버 PC 작업 스케줄러 'COA Server': SYSTEM 계정, 부팅 시 시작, 세션 0의 `pythonw.exe` (로그인·PowerShell 창과 무관)
- 로그: `C:\coa-server\server.log`
- 재시작(관리자 PowerShell): `Stop-ScheduledTask 'COA Server'; Start-ScheduledTask 'COA Server'`

## 페이지 고치기

`public/index.html`만 바꿔 넣으면 됩니다. 서버를 다시 켤 필요 없고, 사용자는 새로고침하면 반영됩니다.
`server.py`를 바꿨다면 위 명령으로 재시작하세요.
