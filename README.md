# iwms

intensive WAS Monitoring System (v1.1.0)

WAS와 웹서버, URL을 주기적으로 확인해 다운과 스레드, JDBC 커넥션 풀 임계치 초과를 알람으로 알리고 성능 수치를 기록하는 감시 도구입니다.

이 저장소는 배포 파일(`iwms.jar`, `iwms-dashboard.war`)과 사용 문서를 제공합니다.

## 목차

- [주요 기능](#주요-기능)
- [요구사항](#요구사항)
- [사용법](#사용법)
- [실행 옵션](#실행-옵션)
- [결과](#결과)
- [제한 사항](#제한-사항)
- [변경 이력](#변경-이력)
- [관련 문서](#관련-문서)

## 주요 기능

- WAS(WebLogic, JBoss, WebSphere, Tomcat, LENA, JEUS)의 힙, 요청 스레드, JDBC 커넥션 풀과 웹서버(Apache, IHS, Nginx, iPlanet)의 처리 현황, URL 응답을 주기적으로 확인합니다.
- 다운, 풀 다운, 스레드와 JDBC, 세션 임계치 초과를 알람으로 알리고, 정상으로 돌아오면 복구 알람을 보냅니다. 백업(작업) 시간대에는 알람을 내지 않습니다.
- DB 없이 동작합니다. 감시 대상, 상태, 이력을 모두 텍스트 파일로 저장하고 CSV, JSON으로 내보낼 수 있습니다.
- 알람은 로그에 남기고, 지정한 명령이나 직접 만든 클래스로 외부(SMS, 메신저 등)에 전달합니다.
- 웹 대시보드에서 그룹과 제품별 현황을 볼 수 있습니다.

## 요구사항

- 에이전트(`iwms.jar`): Java 5 이상 (외부 라이브러리 불필요, 단일 JAR로 실행)
- 대시보드(`iwms-dashboard.war`): Java 6 이상, Servlet 3.0 컨테이너(Tomcat 7 이상)
- 감시 대상 WAS에는 `wascheck/`의 `wasCheck.jsp`(JSP를 배포할 수 없는 Tomcat은 `jmon.war`)를 배포해야 하고, 웹서버는 상태 페이지를 켜야 합니다.

## 사용법

홈 디렉터리 하나에 `iwms.jar`와 `conf/`를 둡니다. `logs/`, `out/`, `data/`는 실행하면 생깁니다.

```sh
mkdir -p /opt/iwms/conf && cd /opt/iwms
cp conf/targets.conf.example conf/targets.conf    # 감시 대상을 고칩니다
java -jar iwms.jar list

```

`list`는 읽은 감시 대상을 보여줍니다. 잘못 적은 항목은 이유와 함께 표시하고 건너뜁니다. 대상이 맞으면 감시를 시작합니다.

```sh
java -jar iwms.jar start

```

`start`는 포그라운드로 실행되며 `targets.conf`의 모든 대상을 감시합니다. 마지막 점검 결과는 다른 터미널에서 `status`로 봅니다.

```sh
java -jar iwms.jar status

```

```
TYPE    ID  GROUP        CODE TARGET                             LAST CHECK           STATUS
URL      1  SALES        URL  order-main                         2026-12-01 15:43:43  URL_OK
WAS      1  SALES        TCT  http://192.0.2.11:8080 order_11_8080 2026-12-01 15:43:43  WAS_OK
WAS      2  SALES        TCT  http://192.0.2.12:8080 order_21_8080 2026-12-01 15:43:41  WAS_DOWN(접속불가)
WEB      1  SALES        APA  http://192.0.2.10:80 order         2026-12-01 15:43:43  WEB_OK

4 target(s), 1 not OK
```

홈 디렉터리가 현재 디렉터리가 아니면 `-Diwms.home`으로 지정하거나 `bin/iwms.sh`를 씁니다.

```sh
java -Diwms.home=/opt/iwms -jar iwms.jar status

```

### 감시 대상 준비

WAS에는 제품에 맞는 `wascheck/<제품>/wasCheck.jsp`를 `<webapps>/checkwas/wasCheck.jsp`로 배포합니다. 에이전트가 이 페이지를 호출하면 힙, 스레드, JDBC 풀 값이 한 줄로 나옵니다. 제품별 파일은 [wascheck/README.md](wascheck/README.md)에 있습니다.

JSP를 배포할 수 없는 Tomcat(7 이상)에는 같은 값을 돌려주는 서블릿 `wascheck/jmon/jmon.war`를 대신 배포합니다. `checkwas.war`로 이름을 바꿔 배포하면 대상 설정을 바꿀 필요가 없습니다.

```sh
curl -d 'display=simple' http://192.0.2.11:8080/checkwas/wasCheck.jsp
 memory:3549/3641  thread:1/200 pool:jdbc/appDS:3/10 jdbc/logDS:0/5

```

웹서버는 상태 페이지를 켭니다. Apache와 IHS는 `mod_status`의 `/server-status`, Nginx는 `stub_status`를 `/nginx_status`에, iPlanet은 `/.perf`입니다. 이 페이지들은 내부 정보를 보여주므로 감시 서버와 대시보드 서버의 IP에서만 접근되게 제한해야 합니다.

### 설정 파일

| 파일 | 내용 |
|---|---|
| `conf/targets.conf` | 감시 대상(필수). `[was <id>]`, `[con <id>]`, `[web <id>]`, `[url <id>]` 절마다 하나 |
| `conf/iwms.conf` | 점검 주기, 타임아웃, 재시도 횟수, 알람 등급과 알림 방식. 없으면 기본값 |
| `conf/schedule.conf` | 백업(작업) 시간대. 그 시간에는 알람을 내지 않고 이력만 남깁니다 |
| `conf/sms.xml` | 담당자 이름별 전화번호 |
| `conf/users.conf` | 대시보드 계정 |

`conf/*.example`에 키마다 설명이 있습니다. 예제의 그룹, 서버, 담당자는 가상의 회사 "sarc"(영업본부 `SALES`, 물류본부 `LOGIS`, 경영지원본부 `MGMT`)를 기준으로 적혀 있습니다.

### 알람 보내기

알람은 항상 `logs/alarm/alarm.log.<날짜>`에 남습니다. 외부로 보내려면 `conf/iwms.conf`에 명령을 지정합니다. 등급(0 복구, 1 정보, 2 경미, 3 주요, 4 심각)과 메시지가 인자로 붙습니다.

```sh
alarm_command=/opt/iwms/bin/send-alarm.sh    # send-alarm.sh <등급> <메시지> [-phone=<번호>]

```

명령 대신 `iwms.alarm.AlarmNotifier`를 구현한 클래스를 `alarm_notifier`에 지정할 수도 있습니다. 두 방식의 예시가 `examples/alarm/`에 있습니다.

### 웹으로 보기

대시보드는 에이전트와 같은 홈 디렉터리를 읽습니다. Tomcat에는 ROOT 컨텍스트로 배포합니다.

```sh
cp conf/users.conf.example /opt/iwms/conf/users.conf    # 계정을 고칩니다
cp iwms-dashboard.war $CATALINA_BASE/webapps/ROOT.war
CATALINA_OPTS="-Diwms.home=/opt/iwms" $CATALINA_HOME/bin/catalina.sh start

```

로그인한 뒤 그룹과 제품을 고르면 인스턴스 목록과 수치(응답시간, 힙, 스레드, JDBC)가 나옵니다. 수치는 화면이 각 서버의 `wasCheck.jsp`와 상태 페이지를 직접 불러 보여주므로 대시보드 서버에서도 감시 대상에 접근할 수 있어야 합니다. 로그인 세션만 확인하고 HTTPS를 쓰지 않으므로 신뢰할 수 있는 네트워크에서 사용해야 합니다.

### 내보내기

저장된 데이터를 CSV나 JSON으로 내보냅니다.

```sh
java -jar iwms.jar export status --format json
java -jar iwms.jar export alarms --days 7 --out alarms.csv

```

## 실행 옵션

| 명령 | 설명 |
|---|---|
| `-h`, `--help` | 도움말 |
| `-v`, `--version` | 버전 출력 |
| `start` | `targets.conf`의 모든 대상 감시 |
| `was <제품> <그룹>` | 한 제품, 한 그룹의 WAS만 감시. 제품: `WLS` `JBS` `WSP` `TCT` `LNA` `JUS`, 관리 콘솔은 `CON` |
| `web <제품> <그룹>` | 한 제품, 한 그룹의 웹서버만 감시. 제품: `APA` `NGX` `IPL` |
| `url <그룹>` | 한 그룹의 URL만 감시 |
| `list` | 읽은 감시 대상 목록 |
| `status [그룹]` | 대상별 마지막 점검 결과 |
| `export <종류>` | 데이터를 CSV나 JSON으로 내보내기. 종류: `status` `events` `alarms` `perf` `targets` |
| `console` | 알람, 점검, 성능, 스냅샷 로그를 보는 대화형 콘솔 |

`export`의 옵션은 아래와 같습니다.

| 옵션 | 설명 |
|---|---|
| `--format` | `csv`(기본) 또는 `json` |
| `--days` | 오늘을 1로 하는 일수 (기본 1). `events`, `alarms`, `perf`에 적용 |
| `--group` | 이 그룹만 |
| `--out` | 저장할 파일 (기본: 표준 출력) |

### 종료 코드

| 코드 | 의미 |
|---|---|
| 0 | 정상. `status`는 모든 대상이 정상 |
| 1 | 잘못된 명령이나 옵션, 감시 대상 없음. `status`는 비정상 대상 있음 |
| 2 | `status`에서 아직 점검 결과가 없음 |

## 결과

- `data/status/<유형>/<id>.status`: 대상별 마지막 점검 결과 (줄마다 `키=값`, UTF-8)
- `logs/alarm/alarm.log.<날짜>`: 알람 (`시각^등급^메시지[^전화번호]`)
- `logs/error/error.log.<날짜>`: 알람, 임계치, 백업 시간대 이력 (`시각^종류^유형^id^ip^port^상태^누적횟수^부가정보`)
- `logs/check/check.log.<날짜>`: 점검 실패 원인
- `logs/perf/<연월>/<제품>/<그룹>/<대상>/`: 성능 수치 (점검마다 한 줄)
- `logs/thrd/`, `logs/snap/`, `out/`: 스레드 상세, 재기동 때 이어받는 상태, 실행 로그
- `data/ds/<id>.list`: WebLogic 인스턴스에서 발견한 JDBC 커넥션 풀

실제 실행 결과의 예가 `samples/`에 있습니다.

## 제한 사항

- 실제 서버로 확인한 대상은 Tomcat 7, 8.5, 9, Apache HTTP Server 2.4, Nginx입니다. WebLogic, JBoss, WebSphere, JEUS, LENA, iPlanet은 모의 서버로만 확인했고, 해당 제품용 `wasCheck.jsp`는 실제 서버에서 실행해 보지 못했습니다.
- 장애가 이어지면 재확인할 때마다 알람이 다시 나갑니다. URL 감시는 재시도와 복구 알람 없이 실패할 때마다 알람을 냅니다.
- 알람과 상태에는 한글 문구(`접속불가`, `임계초과` 등)를 씁니다. 알람, 점검, 성능 로그는 JVM 기본 문자셋으로 씁니다.
- 이력 로그는 `^`로 구분하며 메시지 안의 `^`는 따로 처리하지 않습니다. 다른 도구로 넘길 때는 `export`를 씁니다.
- 감시 대상마다 스레드 하나를 씁니다.
- 대시보드에는 사용자 등록 화면이 없습니다. 계정은 `conf/users.conf`를 고쳐서 관리합니다.
- 대시보드는 로그인 세션만 확인하고 HTTPS, CSRF 방어가 없습니다. 화면에서 서버의 `wasCheck.jsp`를 부를 때 콘솔 계정이 주소에 실립니다.

## 변경 이력

| 버전 | 날짜 | 내용 |
|---|---|---|
| v1.1.0 | 2026-12-02 | 최초 배포. 에이전트, 대시보드, 제품별 `wasCheck.jsp`와 Tomcat용 `jmon.war`, 알림 인터페이스, CSV와 JSON 내보내기 |

변경 내역은 [RELEASE_NOTES.md](RELEASE_NOTES.md)에 있습니다. 각 버전의 배포 파일은 버전별 태그에서 받을 수 있습니다.

## 관련 문서

- [배포 파일](https://github.com/sarcio/iwms): `iwms.jar`, `iwms-dashboard.war`
- [소스 저장소](https://github.com/sarcio/iwms-src)
- [릴리스 노트](RELEASE_NOTES.md)
- [wasCheck.jsp와 jmon 목록](wascheck/README.md)
