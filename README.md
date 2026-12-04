# moana

Monitor and Alarm (v1.1.5)

> 이전의 moana(v0.3.x, jar 하나로 도는 가벼운 감시 도구)는 [moana-lite](https://github.com/sarcio/moana-lite)로 옮겼습니다.

> 이전 이름은 iwms(i-WMS)입니다. v1.1.4부터 파일과 설정 이름이 `moana.jar`, `moana-dashboard.war`, `bin/moana.sh`, `moana.conf`, `moana.allow`, `-Dmoana.home`입니다. 이전 버전에서 올릴 때는 [릴리스 노트](RELEASE_NOTES.md)를 보십시오.

WAS, 웹서버, URL을 주기적으로 점검해 다운과 임계치 초과를 알람으로 알리고 성능 수치를 기록하는 감시 도구입니다. DB 없이 파일만으로 동작합니다.

## 목차

- [구성](#구성)
- [설치 방법](#설치-방법)
- [실행 옵션](#실행-옵션)
- [장애 분석](#장애-분석)
- [결과](#결과)
- [제한 사항](#제한-사항)
- [변경 이력](#변경-이력)

## 구성

```mermaid
flowchart LR
  subgraph mon["감시 서버 (홈 디렉터리 하나)"]
    agent["에이전트<br>moana.jar"]
    files[("conf/ data/ logs/")]
    dash["대시보드 (선택)<br>moana-dashboard.war"]
    agent -->|"상태, 이력, 성능 기록"| files
    files -->|"읽기"| dash
  end
  subgraph targets["감시 대상"]
    was["WAS<br>wasCheck.jsp 또는 jmon.war"]
    web["웹서버<br>상태 페이지"]
    url["URL"]
  end
  agent -->|"HTTP로 주기 점검"| was
  agent --> web
  agent --> url
  dash -.->|"화면의 실시간 수치"| was
  dash -.-> web
  agent -->|"알람"| ext["알람 명령 또는 클래스<br>SMS, 메신저 등"]
  op(["운영자"]) --> dash
```

설치하는 곳은 두 군데입니다.

- **감시 대상**(WAS, 웹서버): 값을 내주는 페이지를 둡니다. WAS에는 파일을 배포하고, 웹서버는 설정만 켭니다.
- **감시 서버**: 값을 모으는 에이전트(수집기)를 실행합니다. 화면이 필요하면 대시보드를 추가로 올립니다.

에이전트는 점검, 기록, 알람을 맡고 대시보드는 에이전트가 남긴 파일을 화면으로 보여줍니다. 감시와 알람은 에이전트만으로 되고, 대시보드는 에이전트가 있어야 쓸 수 있습니다.

## 설치 방법

먼저 이 저장소를 받습니다. 필요한 파일이 모두 들어 있습니다.

```sh
git clone https://github.com/sarcio/moana.git
```

| 받은 파일 | 쓰는 곳 |
|---|---|
| `checkwas/` | 감시 대상 WAS에 배포할 `wasCheck.jsp`(제품별)와 `jmon.war` |
| `moana.jar`, `conf/`, `bin/` | 감시 서버의 에이전트 |
| `moana-dashboard.war` | 감시 서버의 대시보드 |
| `examples/`, `samples/` | 알람 연동 예시, 실행 결과 예 |

설치는 아래 순서로 합니다. 예시에서 감시 서버의 IP는 `192.0.2.5`, 홈 디렉터리는 `/opt/moana`, 받은 위치는 `moana/`입니다.

| 순서 | 설치 위치 | 설치할 것 | 필요 |
|---|---|---|---|
| [1](#1-was) | 감시 대상 WAS마다 | `wasCheck.jsp` 또는 `jmon.war` 배포 | WAS를 감시할 때 |
| [2](#2-웹서버) | 감시 대상 웹서버마다 | 상태 페이지 설정 | 웹서버를 감시할 때 |
| [3](#3-에이전트) | 감시 서버 | 에이전트 `moana.jar` | 필수 |
| [4](#4-대시보드) | 감시 서버 | 대시보드 `moana-dashboard.war`(단독 실행 또는 WAS에 배포) | 선택 |

URL만 감시한다면 1과 2는 건너뜁니다.

### 1. WAS

감시할 WAS마다 그 제품용 `wasCheck.jsp` 하나를 배포합니다. 에이전트가 이 페이지를 호출해 힙, 스레드, JDBC 풀 값을 받습니다.

**지원 WAS**

제품별 `wasCheck.jsp`는 받은 파일의 `checkwas/` 아래에 제품 이름 폴더로 나뉘어 있습니다. 파일 이름은 모두 `wasCheck.jsp`이고, 감시할 WAS에 맞는 폴더의 것을 가져다 씁니다.

| 지원하는 WAS | 파일이 있는 폴더 |
|---|---|
| Tomcat 7 이상, LENA | `checkwas/tomcat/` |
| Tomcat 6 이하 | `checkwas/tomcat6/` |
| WebLogic 6.1 | `checkwas/weblogic6/` |
| WebLogic 8.1 | `checkwas/weblogic8/` |
| WebLogic 9, 10, 11 | `checkwas/weblogic9-11/` |
| WebLogic 12.1 | `checkwas/weblogic12/` |
| JBoss AS 4.2-7.1, EAP 4.3-6 | `checkwas/jboss/` |
| WebSphere 8.5, 9.0 | `checkwas/websphere/` |
| JEUS 5, 6 | `checkwas/jeus/` |

JSP를 배포할 수 없는 Tomcat(7 이상)에는 같은 값을 돌려주는 서블릿 `checkwas/jmon/jmon.war`를 대신 씁니다. Tomcat 전용이고, 다른 WAS는 `wasCheck.jsp`만 지원합니다.

**배포 위치**

가져온 `wasCheck.jsp`를 WAS의 웹 애플리케이션 안에 둡니다. 위치는 정해져 있지 않습니다. 에이전트가 기본으로 호출하는 주소가 `http://<IP>:<포트>/checkwas/wasCheck.jsp`이므로, 컨텍스트 경로가 `/checkwas`인 애플리케이션에 두면 설정할 것이 없습니다.

다른 위치에 두었다면 [3](#3-에이전트)의 `targets.conf`에서 그 대상에 주소를 적습니다.

```ini
wascheck_context = /monitor      # 컨텍스트 경로. 기본 /checkwas
wascheck_src = check.jsp         # 파일 이름. 기본 wasCheck.jsp
```

아래는 Tomcat에 기본 주소로 배포하는 예입니다.

**Tomcat에 JSP로 배포**

```sh
mkdir -p $CATALINA_BASE/webapps/checkwas
cp moana/checkwas/tomcat/wasCheck.jsp $CATALINA_BASE/webapps/checkwas/
```

재기동은 필요 없습니다. 이어서 `$CATALINA_BASE/webapps/checkwas/WEB-INF/web.xml`을 만들어 감시 서버(와 대시보드 서버)의 주소를 적습니다. 적지 않으면 같은 서버에서 부를 때만 응답하므로 에이전트가 403을 받습니다.

```xml
<web-app>
  <context-param><param-name>moana.allow</param-name><param-value>192.0.2.5</param-value></context-param>
</web-app>
```

**Tomcat에 jmon으로 배포**(JSP를 배포할 수 없을 때)

```sh
cp moana/checkwas/jmon/jmon.war $CATALINA_BASE/webapps/
```

war 이름이 컨텍스트 경로가 되므로 `targets.conf`의 이 대상에 `wascheck_context = /jmon`을 적습니다. 감시 서버의 주소는 Tomcat의 JVM 옵션에 `-Dmoana.allow=192.0.2.5`로 더합니다(적지 않으면 같은 서버에서만 응답합니다).

**그 밖의 WAS**

같은 방법입니다. 그 제품용 `wasCheck.jsp`를 웹 애플리케이션 하나에 넣어 배포합니다. 새 애플리케이션을 만들어도 되고 운영 중인 애플리케이션에 넣어도 됩니다.

WebLogic, JEUS, WebSphere(관리 보안을 켠 경우)는 관리자 계정으로 JDBC 풀(JEUS와 WebSphere는 요청 스레드도)을 읽습니다. [3](#3-에이전트)의 `targets.conf`에서 그 대상에 계정을 적습니다. WebSphere는 monitor 역할만 있는 사용자도 됩니다.

```ini
console_id = administrator
console_pw = <비밀번호>
```

**확인**

감시 서버에서 호출해 아래처럼 한 줄이 나오면 됩니다.

```sh
curl -d 'display=simple' http://192.0.2.11:8080/checkwas/wasCheck.jsp    # jmon이면 http://192.0.2.11:8080/jmon/
 memory:3549/3641  thread:1/200 pool:jdbc/appDS:3/10 jdbc/logDS:0/5
```

제품별 `wasCheck.jsp`의 차이와 주의할 점은 [checkwas/README.md](checkwas/README.md)에 있습니다.

### 2. 웹서버

배포할 파일은 없습니다. 웹서버가 가진 상태 페이지를 켜고 감시 서버에서만 보이게 합니다.

**Apache, IHS** (`httpd.conf`, `mod_status` 모듈이 로드되어 있어야 합니다)

```apache
<Location "/server-status">
    SetHandler server-status
    Require ip 192.0.2.5
</Location>
```

**Nginx** (`server` 블록 안)

```nginx
location /nginx_status {
    stub_status;
    allow 192.0.2.5;
    deny all;
}
```

**iPlanet**: 성능 통계 페이지 `/.perf`를 켭니다.

**확인**

```sh
curl http://192.0.2.10/server-status     # Apache, IHS
curl http://192.0.2.20/nginx_status      # Nginx
```

### 3. 에이전트

Java 5 이상만 있으면 됩니다. 받은 파일을 홈 디렉터리에 둡니다.

```sh
mkdir -p /opt/moana
cp moana/moana.jar /opt/moana/
cp -R moana/conf moana/bin /opt/moana/
cd /opt/moana
cp conf/targets.conf.example conf/targets.conf
```

`conf/targets.conf`에 감시 대상을 적습니다. 대상 하나가 절 하나입니다. 에이전트가 도는 중에 고쳐도 5초 안에 반영됩니다. 추가하거나 지우거나 바꾼 대상만 시작, 중지, 재시작하고 나머지 대상은 그대로 둡니다.

```ini
# 1에서 준비한 WAS
[was 1]
mon_group = SALES
product = Tomcat
server = ord-was01
instance = order_11_8080
system_code = ORD              # 같은 서비스의 웹서버와 WAS에 같은 코드. 장애 타임라인에서 함께 보여줍니다
ip_address = 192.0.2.11
port = 8080
#wascheck_context = /jmon      # jmon.war로 배포한 대상만

# 2에서 준비한 웹서버
[web 1]
mon_group = SALES
product = Apache
server = ord-web01
instance = order
system_code = ORD
ip_address = 192.0.2.10
port = 80

# URL
[url 1]
mon_group = SALES
url_name = order-main
url_addr = http://order.sarc.example.com/health
```

읽은 대상을 확인하고 실행합니다.

```sh
bin/moana.sh list                              # 잘못 적은 항목은 이유와 함께 표시
bin/moana.sh check                             # 모든 대상에 한 번씩 물어 응답하는지 확인
nohup bin/moana.sh start > /dev/null 2>&1 &    # 백그라운드 실행. 실행 로그는 out/에 남습니다
bin/moana.sh status                            # 마지막 점검 결과
```

```
TYPE    ID  GROUP        CODE TARGET                             LAST CHECK           STATUS
URL      1  SALES        URL  order-main                         2026-12-01 15:43:43  URL_OK
WAS      1  SALES        TCT  http://192.0.2.11:8080 order_11_8080 2026-12-01 15:43:43  WAS_OK
WAS      2  SALES        TCT  http://192.0.2.12:8080 order_21_8080 2026-12-01 15:43:41  WAS_DOWN(접속불가)
WEB      1  SALES        APA  http://192.0.2.10:80 order         2026-12-01 15:43:43  WEB_OK

4 target(s), 1 not OK
```

`check`는 에이전트와 같은 요청을 대상마다 한 번 보내고, 응답하지 않으면 이유를 보여줍니다. 기록은 남기지 않으므로 대상을 넣은 뒤 에이전트를 띄우기 전에 돌려 봅니다.

```
TYPE    ID  GROUP        CODE TARGET                             RESULT
was      1  SALES        TCT  192.0.2.11:8080 order_11           OK  probe 1.32, memory:840/869 thread:1/200
was      2  SALES        TCT  192.0.2.12:8080 order_21           DENIED  http://192.0.2.12:8080/checkwas/wasCheck.jsp answered 403: the probe refuses this host, put its address in moana.allow of the probe
was      3  SALES        TCT  192.0.2.13:8080 order_31           NOPROBE  http://192.0.2.13:8080/checkwas/wasCheck.jsp answered 404: the server is up, the probe is not there (deploy checkwas there, or fix wascheck_context)

3 target(s), 2 not answering as expected
```

`bin/moana.sh`는 `java -Dmoana.home=/opt/moana -jar moana.jar`와 같습니다. 멈출 때는 프로세스를 종료합니다. `targets.conf`와 `moana.conf`는 실행 중에 고쳐도 5초 안에 반영됩니다.

나머지 설정 파일은 필요할 때 `conf/*.example`을 복사해 만듭니다. 키마다 설명이 예제 안에 있습니다.

| 파일 | 내용 | 필요 |
|---|---|---|
| `conf/targets.conf` | 감시 대상. `[was <id>]`, `[con <id>]`(관리 콘솔), `[web <id>]`, `[url <id>]` | 필수 |
| `conf/moana.conf` | 점검 주기, 타임아웃, 재시도 횟수, 알람 방식 | 없으면 기본값 |
| `conf/schedule.conf` | 알람을 내지 않을 백업(작업) 시간대 | 선택 |
| `conf/sms.xml` | 담당자 이름별 전화번호 | 선택 |

**알람을 외부로 보내기**

알람은 항상 `logs/alarm/alarm.log.<날짜>`에 남습니다. SMS나 메신저로 보내려면 `conf/moana.conf`에 실행할 명령을 적습니다.

```sh
alarm_command=/opt/moana/bin/send-alarm.sh    # send-alarm.sh <등급> <메시지> [-phone=<번호>]
```

등급은 0 복구, 1 정보, 2 경미, 3 주요, 4 심각입니다. 명령 대신 `io.sarc.moana.alarm.AlarmNotifier`를 구현한 클래스를 `alarm_notifier`에 적을 수도 있습니다. 두 방식의 예시가 `examples/alarm/`에 있습니다.

### 4. 대시보드

화면이 필요할 때만 합니다. 에이전트와 같은 홈 디렉터리를 읽습니다. WAS를 따로 두지 않고 war만으로 띄울 수 있습니다(Java 8 이상).

```sh
cp /opt/moana/conf/users.conf.example /opt/moana/conf/users.conf    # 로그인 계정을 고칩니다
java -jar /opt/moana/moana.jar passwd                                  # 비밀번호를 두 번 입력하면 password = ... 줄이 나옵니다
java -jar moana/moana-dashboard.war --home /opt/moana --port 8080      # http://192.0.2.5:8080/
```

예제 계정의 비밀번호(`changeme`)는 문서에 공개되어 있어서, 바꾸지 않으면 로그인을 거부합니다.

옵션은 `--port`(기본 8080), `--address`(받을 주소, 기본 `127.0.0.1`), `--home`, `--work`(작업 폴더, 기본 `<홈>/work/dashboard`)입니다. 기본으로는 이 서버에서만 접속할 수 있습니다. 다른 PC에서 보려면 HTTPS 프록시(Apache, Nginx)를 앞에 두고 프록시만 접속하게 하거나, `--address 0.0.0.0`으로 열되 신뢰할 수 있는 망에서만 씁니다. war를 홈 디렉터리에 두었다면 `/opt/moana/bin/moana.sh dashboard --port 8080`도 같습니다.

이미 쓰는 WAS(Tomcat 7 이상, Java 6 이상)가 있으면 같은 파일을 ROOT 컨텍스트로 올려도 됩니다.

```sh
cp moana/moana-dashboard.war $CATALINA_BASE/webapps/ROOT.war
CATALINA_OPTS="-Dmoana.home=/opt/moana" $CATALINA_HOME/bin/catalina.sh start
```

브라우저로 접속해 로그인하고 그룹과 제품을 고르면 인스턴스 목록과 수치가 나옵니다. 목록의 Last Status는 에이전트의 마지막 점검 결과로, `OK` 말고는 빨간 표시로 `DOWN`, `NOPROBE`(서버는 응답하지만 프로브나 상태 페이지가 없음), `DENIED`(프로브나 상태 페이지가 감시 서버를 막음, `moana.allow` 확인), `POOL`(풀 점검 실패), `THREAD`, `JDBC`, `SESSION`(임계 초과), `ERROR`가 나옵니다. 마우스를 올리면 점검 시각과 전체 상태가 보입니다. 위 메뉴의 Incidents와 JDBC Pools는 [장애 분석](#장애-분석)을 화면으로 보여줍니다. 에이전트가 멈춰 점검 결과가 오래되면(점검 주기의 2배에 1분을 더한 시간, 기본 7분) 주황색 `STALE`과 마지막 정상 시각이 나옵니다. 화면의 실시간 수치는 대시보드가 각 대상을 직접 호출해 얻으므로, 1과 2에서 호출을 제한했다면 대시보드 서버의 IP도 허용해야 합니다.

## 실행 옵션

| 명령 | 설명 |
|---|---|
| `start` | `targets.conf`의 모든 대상 감시 |
| `was <제품> <그룹>` | 한 제품, 한 그룹의 WAS만 감시. 제품: `WLS` `JBS` `WSP` `TCT` `LNA` `JUS`, 관리 콘솔은 `CON` |
| `web <제품> <그룹>` | 한 제품, 한 그룹의 웹서버만 감시. 제품: `APA` `NGX` `IPL` |
| `url <그룹>` | 한 그룹의 URL만 감시 |
| `list` | 읽은 감시 대상 목록 |
| `check [그룹\|id]` | 대상마다 한 번 호출해 응답 여부와 이유(`OK` `DOWN` `NOPROBE` `DENIED` `POOL`)를 표시. 기록은 남기지 않음. 종료 코드 0은 모두 응답, 1은 응답하지 않는 대상 있음 |
| `status [그룹]` | 대상별 마지막 점검 결과. 종료 코드 0은 모두 정상, 1은 비정상 있음, 2는 아직 결과 없음, 3은 수집 지연만 있음(에이전트가 멈췄을 수 있음) |
| `incidents [--days N] [--group G]` | 최근 장애 목록(기본 7일). 장애 알람부터 복구까지가 한 건 |
| `timeline <WAS\|WEB\|URL> <id> [시작 시각]` | 장애 전후에 어느 수치가 먼저 변했는지. 시작 시각을 빼면 그 대상의 마지막 장애. 장애가 없으면 종료 코드 2 |
| `pools [--days N] [--group G]` | 되풀이해 포화되는 JDBC 풀 순위(기본 7일) |
| `export <종류>` | `status` `events` `alarms` `perf` `targets`를 CSV나 JSON으로 내보내기 |
| `console` | 알람, 점검, 성능 로그를 보는 대화형 콘솔 |
| `-v`, `-h` | 버전, 도움말 |

`export` 옵션: `--format csv|json`(기본 csv), `--days N`(오늘을 1로 하는 일수), `--group <그룹>`, `--out <파일>`

```sh
java -jar moana.jar export status --format json
java -jar moana.jar export alarms --days 7 --out alarms.csv
```

## 장애 분석

에이전트가 이미 남기는 성능 로그(`logs/perf/`)와 이력(`logs/error/`)만 읽습니다. 따로 수집하거나 설정할 것은 없고, 함께 볼 대상만 `targets.conf`의 `system_code`로 묶습니다.

**장애 목록과 타임라인**: "무엇이 먼저 변했고 어느 서버부터 봐야 하나"에 답합니다.

```sh
java -jar moana.jar incidents        # 최근 7일 장애
java -jar moana.jar timeline WAS 1   # WAS 1의 마지막 장애 전후
```

```
START                END      TYPE    ID  GROUP        TARGET                         ALARMS     MIN  FIRST ALARM
2026-12-03 10:00:00  10:10:00 WAS      1  SALES        ord-was01 order_11             2           10  WAS_DOWN(접속불가)
```

```
Incident: WAS 1 ord-was01 order_11 (SALES), WAS_DOWN(접속불가)
  from 2026-12-03 10:00:00 to 2026-12-03 10:10:00, 2 alarm(s)
Window 2026-12-03 09:45:00 to 10:15:00, targets: WAS 1 ord-was01 order_11*, WAS 2 ord-was02 order_21, WEB 3 ord-web01 order

What happened, in order (90%/100% use, doubled rate, idle workers at 0, no answer, events):
  09:50:00  ord-web01 order          req/s                  doubled: 25.0 (usually 10.0)
  09:52:00  ord-was01 order_11       pool:ordDS             100% reached (10/10)
  09:56:00  ord-was01 order_11       thread                 90% reached (45/50)
  09:58:00  ord-was01 order_11       thread                 100% reached (50/50)
  09:58:00  ord-was01 order_11       answer                 no figures after this check until 10:10:00
  09:58:00  ord-web01 order          idle workers           dropped to 0 (usually 20)
  10:00:00  ord-was01 order_11       [ERROR]                WAS_DOWN(접속불가)
  10:03:00  ord-was01 order_11       [ERROR]                WAS_DOWN(접속불가)
  10:10:00  ord-was01 order_11       [RECOVER]              WAS_OK
```

이 예에서는 웹서버 요청이 먼저 늘고, 주문 풀이 차고, 스레드가 찬 뒤 WAS가 응답을 멈췄습니다.

- 장애 한 건은 장애 알람부터 복구까지입니다. 복구 기록이 없는 v1.1.2 이전 이력은 앞 알람에서 1시간 넘게 지난 알람을 새 장애로 봅니다.
- 타임라인은 장애 15분 전부터 복구 5분 뒤까지(최대 6시간)이고, 장애 대상과 같은 그룹, 같은 `system_code`의 웹서버와 WAS를 함께 봅니다.
- 잡는 변화:
  - 스레드, 풀, 힙 사용률이 90%와 100%에 처음 닿은 시각
  - 초당 요청(Apache, Nginx)이나 응답 중 연결(Nginx)이 평소의 2배가 된 시각. 평소는 구간 직전 30분의 중앙값입니다
  - Apache 유휴 워커가 0이 된 시각
  - 점검 주기의 2배가 넘도록 수치가 없던 구간(응답 없음)
  - 알람과 복구

**반복 포화 JDBC 풀**: 한 번 닿은 풀보다 여러 날, 같은 시간대에 오래 차는 풀을 먼저 보여줍니다.

```
GROUP           ID  TARGET                     POOL                    FULL  90%+  LONGEST  TOTAL    PEAK      HOURS (FULL ON 2+ DAYS)
SALES            1  ord-was01 order_11         ordDS                     4d    4d  12m      37m      10/10     17h (3d)
SALES            1  ord-was01 order_11         batchDS                   1d    1d  -        -        5/5
SALES            2  ord-was02 order_21         logDS                     0d    1d  -        -        9/10
```

포화는 커넥션을 모두 쓴 점검입니다. 열은 포화 일수, 90% 이상 일수, 최장 연속 포화, 포화 합계, 최고 사용, 2일 이상 포화된 시간대입니다. 수치가 없던 시간은 연속 포화에 넣지 않고 거기서 끊습니다.

대시보드의 Incidents 메뉴는 대상별 차트(장애 구간, 응답 없는 구간은 회색, 알람은 빨간 선, 복구는 초록 선)와 순서표로, JDBC Pools 메뉴는 같은 순위표로 보여줍니다.

## 결과

| 위치 | 내용 |
|---|---|
| `data/status/<유형>/<id>.status` | 대상별 마지막 점검 결과(줄마다 `키=값`) |
| `logs/alarm/alarm.log.<날짜>` | 알람(`시각^등급^메시지[^전화번호]`) |
| `logs/error/error.log.<날짜>` | 알람(`ERROR`), 복구(`RECOVER`), 임계치, 백업 시간대 이력 |
| `logs/check/check.log.<날짜>` | 점검 실패 원인 |
| `logs/perf/<연월>/<제품>/<그룹>/<대상>/` | 성능 수치(점검마다 한 줄) |
| `logs/thrd/` | 스레드가 임계치에 이르렀을 때 처리 중이던 요청 |

모두 텍스트 파일입니다. 실제 실행 결과의 예가 `samples/`에 있습니다.

## 제한 사항

- 실제 서버로 확인한 대상은 Tomcat 7, 8.5, 9, WebLogic 8.1, 9.2, 10.3.6, JEUS 5, 6, WebSphere 8.5.5, 9.0.5, JBoss AS 4.2, 5.1, 6.1, 7.1, EAP 4.3, 6.1, 6.2, Apache HTTP Server 2.4, Nginx입니다. WebLogic 6.1과 12.1, JBoss 4.0, 4.1, WildFly와 EAP 7 이상, LENA, iPlanet은 모의 서버로만 확인했습니다.
- `jmon.war`는 Tomcat 전용입니다. 다른 WAS는 `wasCheck.jsp`만 지원합니다.
- 장애가 이어지면 재확인할 때마다 알람이 다시 나갑니다. URL 감시는 복구 알람이 없습니다.
- 대시보드는 HTTP만 받습니다. 다른 PC에서 볼 때는 HTTPS 프록시를 앞에 둡니다. 계정은 `conf/users.conf`를 고쳐서 관리하며, 풀 정보 삭제는 관리자(`sysop_yn = Y`)만 할 수 있습니다.
- 로그는 `^`로 구분하며 메시지 안의 `^`는 따로 처리하지 않습니다. 다른 도구로 넘길 때는 `export`를 씁니다.

## 변경 이력

| 버전 | 날짜 | 내용 |
|---|---|---|
| v1.1.3 | 2026-12-04 | 장애 타임라인(`incidents`, `timeline`), 반복 포화 JDBC 풀 순위(`pools`), 대시보드 Incidents와 JDBC Pools 메뉴 |
| v1.1.4 | 2026-12-04 | 이름을 iwms에서 moana로 바꿈(`moana.jar`, `moana-dashboard.war`, `moana.conf`, `moana.allow`, `-Dmoana.home`, 패키지 `io.sarc.moana`) |
| v1.1.5 | 2026-12-04 | 남은 옛 이름 정리: 대시보드 화면 파일 이름(`/Login.jsp`, `/Main.jsp` 등), 로그인 그림, 콘솔 프롬프트, 알람 형식 기본값 `DEFAULT` |
| v1.1.2 | 2026-12-04 | `check` 명령, 프로브 없음(`NOPROBE`)과 차단(`DENIED`)을 `DOWN`과 구분 |
| v1.1.1 | 2026-12-03 | 대시보드 접근 제어 강화, 프로브 기본 차단, 비밀번호 해시 변경 |
| v1.1.0 | 2026-12-02 | 최초 배포 |

자세한 내용은 [릴리스 노트](RELEASE_NOTES.md)에, `wasCheck.jsp`와 `jmon`의 제품별 설명은 [checkwas/README.md](checkwas/README.md)에 있습니다.
