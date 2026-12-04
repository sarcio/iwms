# wasCheck.jsp와 jmon

감시 대상 WAS에 `<webapps>/checkwas/wasCheck.jsp`로 배포하는 페이지입니다. 에이전트와 대시보드가 이 페이지를 호출해
힙, 스레드, JDBC 커넥션 풀 값을 한 줄로 받습니다. 제품에 맞는 폴더의 파일을 씁니다.

| 폴더 | 대상 | 버전 | 실제 서버 확인 |
|---|---|---|---|
| `tomcat` | Tomcat 7 이상, LENA | 1.32 | Tomcat 7.0.109, 8.5, 9.0, 9.0.124 |
| `jmon` | Tomcat 7 이상(JSP를 배포할 수 없는 서버) | 1.32 | Tomcat 7.0.109, 8.5, 9.0, 9.0.124 |
| `tomcat6` | Tomcat 6 이하 | 1.22 | Tomcat 9.0 |
| `weblogic6` | WebLogic 6.1 | 1.11 | 확인하지 못함 |
| `weblogic8` | WebLogic 8.1 | 1.12 | WebLogic 8.1 SP6 |
| `weblogic9-11` | WebLogic 9, 10, 11 | 1.22 | WebLogic 9.2 MP3, 10.3.6 |
| `weblogic12` | WebLogic 12.1 | 1.33 | 확인하지 못함 |
| `jboss` | JBoss AS 4.2-7.1, EAP 4.3-6.x | 1.41 | JBoss AS 4.2.2, 5.1.0, 6.1.0, 7.1.0, EAP 4.3.0 CP09, 6.1.0, 6.2.0 |
| `websphere` | WebSphere 8.5, 9.0 | 1.31 | WebSphere 8.5.5.31, 9.0.5.29 |
| `jeus` | JEUS 5, 6 | 1.31 | JEUS 5.0 Fix#27, 6.0 Fix#5 |

- `tomcat6`은 요청 스레드가 아니라 JVM 전체 스레드를 세고 JDBC 풀 정보가 없습니다.
- "확인하지 못함"인 페이지는 해당 WAS에서 실행해 보지 못했고, 에이전트 쪽 처리만 모의 서버로 확인했습니다. 쓰기 전에 아래 "주의할 점"을 보십시오.
- 버전은 페이지 제목에 들어 있고, 에이전트가 대상별로 기록합니다.

## 출력 형식
에이전트는 `display=simple`로 호출해 아래 한 줄을 읽습니다. 제목 줄(`<title>...Version 1.xx)</title>`)이 먼저 나와야 합니다.
```
 memory:<여유MB>/<최대MB>  thread:<사용>/<최대> pool:<이름>:<사용>/<최대> <이름>:<사용>/<최대>
```
스레드가 `was_thread_info_limit`에 이르면 에이전트가 `display=THREAD`로 한 번 더 호출해 처리 중인 요청을 `logs/thrd/`에 남깁니다.
`Name`, `Request=`, `Time=`가 든 줄을 요청마다 하나씩 냅니다. 이 요청에 응답하는 것은 `weblogic6`, `weblogic8`, `weblogic9-11`, `tomcat`, `jmon`, `jeus`, `jboss`입니다.

## tomcat (Tomcat 7 이상)
- 힙, 포트(`listen_port`)에 해당하는 커넥터의 요청 스레드, JDBC 풀(전역 리소스와 웹앱 리소스, 기본 풀 DBCP2와 tomcat-jdbc 풀 모두)을 JMX로 읽습니다. DB에 쿼리를 보내지 않습니다.
- `conf/context.xml`에 리소스를 두면 앱마다 같은 이름의 풀이 따로 생깁니다. 이렇게 이름이 겹치는 풀은 `jdbc/ordDS@order`처럼 앱 이름을 붙입니다(루트 앱은 `@ROOT`).
- `display=THREAD`는 처리 중인 요청의 스레드 이름, 메서드와 URI, 경과 시간, 호출 주소를 냅니다. 쿼리 문자열은 내지 않습니다.
- 호출을 허용할 주소를 `WEB-INF/web.xml`의 컨텍스트 파라미터 `moana.allow`에 쉼표로 적으면 그 밖의 주소는 403으로 거부합니다.
  끝이 `.`이나 `:`인 항목은 접두어입니다(`192.0.2.`). 적지 않으면 같은 서버(루프백)에서만 호출할 수 있으므로 감시 서버와 대시보드 서버의 주소를 꼭 적습니다.
  누구에게나 열려면 `*`를 적습니다. 거부할 때는 403과 함께 `moana.allow`를 적으라는 문구를 돌려줍니다.
  ```xml
  <context-param><param-name>moana.allow</param-name><param-value>192.0.2.5,192.0.2.6</param-value></context-param>
  ```
- Tomcat 7.0.109, 8.5, 9.0에서 확인한 것: 위 값들, 기본 풀(DBCP, DBCP2)과 tomcat-jdbc 풀에서 커넥션을 잡았을 때 사용 수 증가, 스레드 상세가 에이전트의 `logs/thrd/`에 남는 것, `moana.allow`의 허용과 거부.

## weblogic8, weblogic9-11
- 호출할 때 `listen_ip`, `listen_port`, `console_id`, `console_pw`가 필요합니다. 에이전트는 대상의 `ip_address`, `port`, `console_id`, `console_pw`를 보냅니다. 페이지가 이 주소로 자기 서버에 접속하므로 WAS 안에서도 같은 주소로 접속되어야 합니다.
- 도메인에 등록한 풀마다 커넥션을 빌려 `select 1 from dual`(DB2, SQL Server는 해당 문법)을 실행합니다. 실패하거나 결과가 없으면 오류(500)로 응답하고, 에이전트는 이를 받아 `poolcheck=NO`로 다시 호출한 뒤 `POOL_DOWN`으로 알립니다. 애플리케이션 안에 정의한 데이터소스는 사용 수만 나오고 점검 쿼리는 하지 않습니다.
- 스레드: 8.1은 실행 큐, 9 이상은 스레드 풀 런타임의 값입니다. `display=THREAD`는 처리 중인 요청의 스레드 이름, 메서드와 경로, 경과 시간을 냅니다.
- WebLogic 8.1 SP6, 9.2 MP3, 10.3.6에서 확인한 것: 힙, 스레드(대기 중인 요청 포함), 풀 사용 수 증가, 첫 번째 풀과 두 번째 풀 각각의 쿼리 실패와 0행, 그때 커넥션이 반납되는 것, 스레드 상세, 에이전트의 `POOL_DOWN` 알람과 복구 알람.

## jeus (JEUS 5, 6)
- 감시할 컨테이너에 배포합니다. 같은 JVM 안의 JEUS MBean을 읽으므로 JEUS의 주소나 포트는 필요 없습니다.
- 대상에 `console_id`, `console_pw`(컨테이너를 조회할 수 있는 JEUS 계정, 예: administrator)를 적습니다. 페이지가 이 계정으로 서버 안에서 로그인해 아래 값을 읽습니다.
  - 스레드: 포트(`listen_port`)가 같은 웹 리스너의 작업 스레드 중 요청을 처리 중인 수와 최대 수. 같은 포트가 없으면 모든 웹 리스너를 더합니다.
  - JDBC 풀: 컨테이너의 커넥션 풀별 사용 수와 최대 수. JEUS는 처음 조회될 때 풀을 만들므로, 아직 쓰이지 않은 데이터소스는 나오지 않습니다. DB에 쿼리를 보내지 않습니다.
- 계정이 없거나 로그인에 실패하면 풀을 빼고 스레드는 JVM 전체 스레드 수로 냅니다. 이때도 200으로 응답하고 이유를 WAS 표준 출력에 남깁니다.
- `display=THREAD`는 처리 중인 요청의 스레드 이름, URI, 경과 시간을 냅니다.
- 호출 주소 제한(`moana.allow`)은 `tomcat`과 같습니다.
- JEUS 5.0 Fix#27, 6.0 Fix#5에서 확인한 것: 힙, 웹 리스너 스레드, 풀 사용 수 증가와 반납, 스레드 상세, 계정이 없거나 틀린 경우, `poolcheck=NO`, 실제 Java 5 에이전트로 수치 기록, JDBC 임계치 이력, `logs/thrd/` 기록. JEUS 7 이상은 확인하지 못했습니다.

## jboss (JBoss AS 4.2-7.1, EAP 4.3-6.x)
- 버전마다 폴더가 나뉘어 있지 않고 한 파일이 모든 버전을 처리합니다. 같은 서버 안의 값을 읽으므로 계정이 필요 없습니다.
  - 스레드: 포트(`listen_port`)가 같은 커넥터의 사용 중인 스레드 수와 최대 수. 같은 포트가 없으면(NAT 뒤에 있거나 앞에 Apache가 있는 경우) AJP 커넥터를 쓰고, 대상에 `jbs_thread_type = HTTP`를 적으면 HTTP 커넥터를 씁니다.
  - JDBC 풀: 데이터소스별 사용 중인 연결 수와 최대 풀 크기. 이름은 JNDI 이름에서 `java:`와 `jboss/datasources/`를 뺀 것입니다. 함께 설치되는 예제 데이터소스 `DefaultDS`(4-6)와 `ExampleDS`(7, EAP 6)는 뺍니다. DB에 쿼리를 보내지 않습니다.
- JBoss AS 4-6과 EAP 4, 5는 MBean(`jboss.web`, `jboss.jca`)을 읽습니다. JBoss AS 7과 EAP 6은 이 값을 MBean으로 내주지 않으므로 서버의 JBoss Web 커넥터와 IronJacamar 풀 객체를 직접 읽습니다. 읽지 못하면 JVM 전체 스레드 수만 내고 이유를 서버 로그에 남깁니다.
- `display=THREAD`는 그 커넥터에서 처리 중인 요청의 스레드 이름, URI, 경과 시간을 냅니다.
- 호출 주소 제한(`moana.allow`)은 `tomcat`과 같습니다.
- JBoss AS 4.2.2, 5.1.0, 6.1.0, 7.1.0, EAP 4.3.0 CP09, 6.1.0, 6.2.0에서 확인한 것: 힙, 커넥터 스레드, 데이터소스 2개의 사용 수 증가와 반납, 포트가 맞지 않을 때 AJP 커넥터, `poolcheck=NO`, 스레드 상세, 에이전트와 대시보드 화면(EAP 6.2). 예전 페이지(`jboss4`, `jboss5`, `jboss6`)는 AJP 커넥터만 세고, EAP 6에서는 풀 최대값 대신 만들어진 연결 수를 냈습니다.

## websphere (WebSphere 8.5, 9.0)
- 같은 서버의 MBean과 PMI 통계를 읽습니다. PMI가 켜져 있어야 합니다(기본값인 basic이면 됩니다).
- 관리 보안이 켜져 있으면 대상에 `console_id`, `console_pw`(monitor 이상의 역할이 있는 사용자)를 적습니다. 페이지가 이 계정으로 서버 안에서 로그인합니다.
  - 스레드: `WebContainer` 스레드 풀의 활성 스레드 수와 최대 크기
  - JDBC 풀: 서버의 데이터소스별 사용 중인 연결 수(풀 크기에서 여유 연결 수를 뺀 값)와 `maxConnections`. 이름은 JNDI 이름입니다. WebSphere는 데이터소스를 처음 조회할 때 풀을 만들므로, 아직 쓰이지 않은 데이터소스는 나오지 않습니다. DB에 쿼리를 보내지 않습니다.
- 계정이 없거나 로그인에 실패하면 풀을 빼고 스레드는 JVM의 `WebContainer` 스레드 수로 냅니다. 이때도 200으로 응답하고 이유를 `SystemOut.log`에 남깁니다.
- `display=THREAD`는 지원하지 않습니다. WebSphere는 스레드마다 처리 중인 요청을 MBean으로 보여주지 않습니다.
- 호출 주소 제한(`moana.allow`)은 `tomcat`과 같습니다.
- WebSphere 8.5.5.31, 9.0.5.29(관리 보안 켜짐)에서 확인한 것: 힙, 스레드, 데이터소스 2개의 사용 수 증가와 반납, 아직 쓰지 않은 풀, 계정이 없거나 틀린 경우, `poolcheck=NO`, 실제 Java 5 에이전트로 수치 기록, 스레드와 JDBC 임계치 알람과 복구 알람, 대시보드 화면. WebSphere 8.0 이하와 Liberty는 확인하지 못했습니다.

## jmon (JSP를 배포할 수 없는 Tomcat)
JSP 컴파일을 막아 두었거나 컴파일된 클래스만 반입할 수 있는 서버에 `tomcat` 대신 배포하는 서블릿 war(`jmon/jmon.war`)입니다.
파라미터(`display`, `listen_port`, `poolcheck`), 응답 줄, 스레드 상세, 호출 주소 제한, 제목의 버전이 `tomcat`과 같습니다.

- Java 6 이상, Tomcat 7 이상(javax.servlet)에서 동작하고 외부 라이브러리가 없습니다. Tomcat 10 이상(jakarta)은 지원하지 않습니다.
- 배포와 대상 설정

  | 배포 이름 | 대상 설정 |
  |---|---|
  | `<webapps>/jmon.war` 그대로 | `targets.conf`의 대상에 `wascheck_context = /jmon` |
  | `<webapps>/checkwas.war`로 이름을 바꿈 | 바꿀 것 없음(`wasCheck.jsp`와 같은 주소) |

  `/wasCheck.jsp`를 서블릿에 직접 매핑해 두어 JSP 없이 응답합니다.
- 호출 주소 제한: war 안의 `WEB-INF/web.xml`에 `moana.allow`를 넣거나, war를 고치지 않고 JVM 옵션 `-Dmoana.allow=...`로 지정합니다.

## 주의할 점
실제 서버에서 확인하지 못한 페이지에는 아래 문제가 있습니다. `weblogic8`과 `weblogic9-11`은 같은 문제를 실제 서버에서 재현한 뒤 고쳤습니다.

| 대상 | 문제 |
|---|---|
| `weblogic6`, `weblogic12` | 첫 번째 풀의 점검 쿼리가 실패하면 그 커넥션을 반납하지 않습니다. 점검할 때마다 하나씩 쌓여 풀이 고갈됩니다 |
| `weblogic6`, `weblogic12` | 두 번째 이후 풀의 점검 쿼리가 실패하면 정상으로 응답해 풀 다운을 알리지 못합니다. 결과가 0행인 풀도 정상으로 봅니다 |
| `tomcat6` | 요청 스레드가 아니라 JVM 전체 스레드를 셉니다. 풀 정보가 없습니다 |
| `tomcat`, `jmon`, `jeus`, `jboss`, `websphere`를 뺀 전체 | 호출 주소 제한이 없습니다. `display=INFO`는 시스템 속성을, `ALL`은 모든 스레드의 스택과 처리 중인 요청의 주소를 보여줍니다. 웹 서버나 WAS 설정으로 호출 주소를 제한하십시오 |
| `weblogic*`, `jeus`, `websphere` | 관리 콘솔 계정을 요청 파라미터(`console_id`, `console_pw`)로 받습니다. 에이전트와 대시보드는 POST 본문으로 보내 WAS 접근 로그에 남지 않지만, 프로브는 GET 주소로 받아도 응답합니다 |
| `tomcat`, `jmon`, `jeus`, `jboss`, `websphere`를 뺀 전체 | 호출될 때마다 WAS 표준 출력에 한 줄씩 기록합니다 |

- 내부 정보를 보여주는 페이지이므로 감시 서버와 대시보드 서버의 IP에서만 접근되게 제한하십시오.
