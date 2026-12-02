# iwms

Intensive WAS Monitoring System (v1.1.0)

WAS, 웹서버, URL을 주기적으로 점검해 다운과 임계치 초과를 알람으로 알리고 성능 수치를 기록하는 감시 도구입니다. DB 없이 파일만으로 동작합니다.

## 목차

- [구성](#구성)
- [설치 방법](#설치-방법)
- [실행 옵션](#실행-옵션)
- [결과](#결과)
- [제한 사항](#제한-사항)
- [변경 이력](#변경-이력)

## 구성

```mermaid
flowchart LR
  subgraph mon["감시 서버 (홈 디렉터리 하나)"]
    agent["에이전트<br>iwms.jar"]
    files[("conf/ data/ logs/")]
    dash["대시보드 (선택)<br>iwms-dashboard.war"]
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

아래 순서대로 합니다. 예시에서 감시 서버의 IP는 `192.0.2.5`, 홈 디렉터리는 `/opt/iwms`입니다.

| 순서 | 설치 위치 | 설치할 것 | 필요 |
|---|---|---|---|
| [1](#1-was) | 감시 대상 WAS마다 | `wasCheck.jsp` 또는 `jmon.war` 배포 | WAS를 감시할 때 |
| [2](#2-웹서버) | 감시 대상 웹서버마다 | 상태 페이지 설정 | 웹서버를 감시할 때 |
| [3](#3-에이전트) | 감시 서버 | 에이전트 `iwms.jar` | 필수 |
| [4](#4-대시보드) | 감시 서버의 Tomcat | 대시보드 `iwms-dashboard.war` | 선택 |

URL만 감시한다면 1과 2는 건너뜁니다.

### 1. WAS

WAS 종류에 따라 배포할 파일이 다릅니다.

| WAS | 배포할 파일 |
|---|---|
| Tomcat 7 이상, LENA | `wascheck/tct9/wasCheck.jsp` |
| Tomcat 7 이상인데 JSP를 배포할 수 없음 | `wascheck/jmon/jmon.war` |
| Tomcat 6 이하 | `wascheck/tct/wasCheck.jsp` |
| WebLogic 6.1 / 8.1 / 9~11 / 12.1 | `wascheck/wls6`, `wls8`, `wls9`, `wls12`의 `wasCheck.jsp` |
| JBoss 4 / 5 / 6(EAP 6) | `wascheck/jbs4`, `jbs5`, `jbs6`의 `wasCheck.jsp` |
| WebSphere | `wascheck/wsp/wasCheck.jsp` |
| JEUS / JEUS 5 | `wascheck/jus`, `jus5`의 `wasCheck.jsp` |

`jmon.war`는 Tomcat 전용입니다. 다른 WAS에서 JSP를 배포할 수 없으면 지금은 방법이 없습니다.

**Tomcat에 JSP로 배포**

```sh
mkdir -p $CATALINA_BASE/webapps/checkwas
cp wascheck/tct9/wasCheck.jsp $CATALINA_BASE/webapps/checkwas/
```

재기동은 필요 없습니다. 호출을 감시 서버로 제한하려면 `$CATALINA_BASE/webapps/checkwas/WEB-INF/web.xml`을 만들어 주소를 적습니다.

```xml
<web-app>
  <context-param><param-name>iwms.allow</param-name><param-value>192.0.2.5</param-value></context-param>
</web-app>
```

**Tomcat에 jmon으로 배포**(JSP를 쓸 수 없을 때)

```sh
cp wascheck/jmon/jmon.war $CATALINA_BASE/webapps/
```

주소가 `/jmon`이 되므로 3의 `targets.conf`에서 이 대상에 `wascheck_context = /jmon`을 적습니다. 호출 제한은 Tomcat의 JVM 옵션에 `-Diwms.allow=192.0.2.5`를 더합니다.

**그 밖의 WAS**

제품에 맞는 `wasCheck.jsp`를 컨텍스트 경로가 `/checkwas`인 웹 애플리케이션에 넣어 배포합니다. 이미 운영 중인 애플리케이션에 넣어도 됩니다. 그때는 `targets.conf`의 대상에 `wascheck_context = /<그 애플리케이션의 경로>`를 적습니다.

**확인**

감시 서버에서 호출해 아래처럼 한 줄이 나오면 됩니다.

```sh
curl -d 'display=simple' http://192.0.2.11:8080/checkwas/wasCheck.jsp    # jmon이면 http://192.0.2.11:8080/jmon/
 memory:3549/3641  thread:1/200 pool:jdbc/appDS:3/10 jdbc/logDS:0/5
```

제품별 차이와 주의할 점은 [wascheck/README.md](wascheck/README.md)에 있습니다.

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

Java 5 이상만 있으면 됩니다. 이 저장소의 파일을 홈 디렉터리에 둡니다.

```sh
mkdir -p /opt/iwms && cd /opt/iwms
cp <받은 위치>/iwms.jar .
cp -R <받은 위치>/conf <받은 위치>/bin .
cp conf/targets.conf.example conf/targets.conf
```

`conf/targets.conf`에 감시 대상을 적습니다. 대상 하나가 절 하나입니다.

```ini
# 1에서 준비한 WAS
[was 1]
mon_group = SALES
product = Tomcat
server = ord-was01
instance = order_11_8080
ip_address = 192.0.2.11
port = 8080
#wascheck_context = /jmon      # jmon.war로 배포한 대상만

# 2에서 준비한 웹서버
[web 1]
mon_group = SALES
product = Apache
server = ord-web01
instance = order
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
bin/iwms.sh list                              # 잘못 적은 항목은 이유와 함께 표시
nohup bin/iwms.sh start > /dev/null 2>&1 &    # 백그라운드 실행. 실행 로그는 out/에 남습니다
bin/iwms.sh status                            # 마지막 점검 결과
```

```
TYPE    ID  GROUP        CODE TARGET                             LAST CHECK           STATUS
URL      1  SALES        URL  order-main                         2026-12-01 15:43:43  URL_OK
WAS      1  SALES        TCT  http://192.0.2.11:8080 order_11_8080 2026-12-01 15:43:43  WAS_OK
WAS      2  SALES        TCT  http://192.0.2.12:8080 order_21_8080 2026-12-01 15:43:41  WAS_DOWN(접속불가)
WEB      1  SALES        APA  http://192.0.2.10:80 order         2026-12-01 15:43:43  WEB_OK

4 target(s), 1 not OK
```

`bin/iwms.sh`는 `java -Diwms.home=/opt/iwms -jar iwms.jar`와 같습니다. 멈출 때는 프로세스를 종료합니다. `targets.conf`를 고친 뒤에는 에이전트를 다시 실행합니다.

나머지 설정 파일은 필요할 때 `conf/*.example`을 복사해 만듭니다. 키마다 설명이 예제 안에 있습니다.

| 파일 | 내용 | 필요 |
|---|---|---|
| `conf/targets.conf` | 감시 대상. `[was <id>]`, `[con <id>]`(관리 콘솔), `[web <id>]`, `[url <id>]` | 필수 |
| `conf/iwms.conf` | 점검 주기, 타임아웃, 재시도 횟수, 알람 방식 | 없으면 기본값 |
| `conf/schedule.conf` | 알람을 내지 않을 백업(작업) 시간대 | 선택 |
| `conf/sms.xml` | 담당자 이름별 전화번호 | 선택 |

**알람을 외부로 보내기**

알람은 항상 `logs/alarm/alarm.log.<날짜>`에 남습니다. SMS나 메신저로 보내려면 `conf/iwms.conf`에 실행할 명령을 적습니다.

```sh
alarm_command=/opt/iwms/bin/send-alarm.sh    # send-alarm.sh <등급> <메시지> [-phone=<번호>]
```

등급은 0 복구, 1 정보, 2 경미, 3 주요, 4 심각입니다. 명령 대신 `iwms.alarm.AlarmNotifier`를 구현한 클래스를 `alarm_notifier`에 적을 수도 있습니다. 두 방식의 예시가 `examples/alarm/`에 있습니다.

### 4. 대시보드

화면이 필요할 때만 합니다. Java 6 이상과 Tomcat 7 이상이 필요하고, 에이전트와 같은 홈 디렉터리를 읽습니다.

```sh
cp conf/users.conf.example /opt/iwms/conf/users.conf    # 로그인 계정을 고칩니다
cp iwms-dashboard.war $CATALINA_BASE/webapps/ROOT.war   # ROOT 컨텍스트로 배포
CATALINA_OPTS="-Diwms.home=/opt/iwms" $CATALINA_HOME/bin/catalina.sh start
```

브라우저로 접속해 로그인하고 그룹과 제품을 고르면 인스턴스 목록과 수치가 나옵니다. 화면의 실시간 수치는 대시보드가 각 대상을 직접 호출해 얻으므로, 1과 2에서 호출을 제한했다면 대시보드 서버의 IP도 허용해야 합니다.

## 실행 옵션

| 명령 | 설명 |
|---|---|
| `start` | `targets.conf`의 모든 대상 감시 |
| `was <제품> <그룹>` | 한 제품, 한 그룹의 WAS만 감시. 제품: `WLS` `JBS` `WSP` `TCT` `LNA` `JUS`, 관리 콘솔은 `CON` |
| `web <제품> <그룹>` | 한 제품, 한 그룹의 웹서버만 감시. 제품: `APA` `NGX` `IPL` |
| `url <그룹>` | 한 그룹의 URL만 감시 |
| `list` | 읽은 감시 대상 목록 |
| `status [그룹]` | 대상별 마지막 점검 결과. 종료 코드 0은 모두 정상, 1은 비정상 있음, 2는 아직 결과 없음 |
| `export <종류>` | `status` `events` `alarms` `perf` `targets`를 CSV나 JSON으로 내보내기 |
| `console` | 알람, 점검, 성능 로그를 보는 대화형 콘솔 |
| `-v`, `-h` | 버전, 도움말 |

`export` 옵션: `--format csv|json`(기본 csv), `--days N`(오늘을 1로 하는 일수), `--group <그룹>`, `--out <파일>`

```sh
java -jar iwms.jar export status --format json
java -jar iwms.jar export alarms --days 7 --out alarms.csv
```

## 결과

| 위치 | 내용 |
|---|---|
| `data/status/<유형>/<id>.status` | 대상별 마지막 점검 결과(줄마다 `키=값`) |
| `logs/alarm/alarm.log.<날짜>` | 알람(`시각^등급^메시지[^전화번호]`) |
| `logs/error/error.log.<날짜>` | 알람, 임계치, 백업 시간대 이력 |
| `logs/check/check.log.<날짜>` | 점검 실패 원인 |
| `logs/perf/<연월>/<제품>/<그룹>/<대상>/` | 성능 수치(점검마다 한 줄) |
| `logs/thrd/` | 스레드가 임계치에 이르렀을 때 처리 중이던 요청 |

모두 텍스트 파일입니다. 실제 실행 결과의 예가 `samples/`에 있습니다.

## 제한 사항

- 실제 서버로 확인한 대상은 Tomcat 7, 8.5, 9, Apache HTTP Server 2.4, Nginx입니다. WebLogic, JBoss, WebSphere, JEUS, LENA, iPlanet은 모의 서버로만 확인했습니다.
- `jmon.war`는 Tomcat 전용입니다. 다른 WAS는 `wasCheck.jsp`만 지원합니다.
- 장애가 이어지면 재확인할 때마다 알람이 다시 나갑니다. URL 감시는 복구 알람이 없습니다.
- 대시보드는 로그인 세션만 확인하고 HTTPS를 쓰지 않으므로 신뢰할 수 있는 네트워크에서만 씁니다. 계정은 `conf/users.conf`를 고쳐서 관리합니다.
- 로그는 `^`로 구분하며 메시지 안의 `^`는 따로 처리하지 않습니다. 다른 도구로 넘길 때는 `export`를 씁니다.

## 변경 이력

| 버전 | 날짜 | 내용 |
|---|---|---|
| v1.1.0 | 2026-12-02 | 최초 배포 |

자세한 내용은 [릴리스 노트](RELEASE_NOTES.md)에, `wasCheck.jsp`와 `jmon`의 제품별 설명은 [wascheck/README.md](wascheck/README.md)에 있습니다.
