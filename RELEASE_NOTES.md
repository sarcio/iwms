# 릴리스 노트

버전 번호는 버그 수정이면 끝자리, 기능이나 동작이 바뀌면 가운데 자리를 올립니다.

## v1.1.5 (2026-12-04)

v1.1.4에 남은 옛 이름 iwms를 마저 정리했습니다. 감시 방식은 그대로입니다.

### Changed
- 대시보드 화면 파일 이름에서 `iWMS` 접두어를 뗐습니다. 로그인은 `/Login.jsp`, 메인은 `/Main.jsp`, 목록과 상세는 `/mon/MonWAS.jsp`, `/view/ViewTCT.jsp` 같은 이름입니다. 옛 주소를 즐겨찾기했다면 `/`로 들어가 다시 저장합니다.
- 로그인 화면 그림과 테마 파일(`moana-theme.css`)의 이름이 moana입니다.
- `console` 명령의 프롬프트가 `moana>`입니다(v1.1.4에서 `i-wms>`로 남았던 것).
- `alarm_format`의 기본값 이름이 `DEFAULT`입니다. `TABLE_FORMAT`이 아닌 값은 모두 기본 형식이라, 설정에 `IWMS_DEFAULT`가 적혀 있어도 그대로 동작합니다.

### Tested
- 모의 서버 테스트 108개(JDK 8과 실제 Java 5), 대시보드 테스트 43개.

## v1.1.4 (2026-12-04)

제품 이름을 iwms(i-WMS)에서 moana로 바꿨습니다. 감시 방식과 화면은 그대로이고, 파일, 설정, 패키지 이름과 표시 이름만 바뀌었습니다.

### Changed
- 파일 이름: `iwms.jar`는 `moana.jar`, `iwms-dashboard.war`는 `moana-dashboard.war`, `bin/iwms.sh`는 `bin/moana.sh`입니다.
- 설정 이름: `conf/iwms.conf`는 `conf/moana.conf`, 홈 지정은 `-Dmoana.home`(컨텍스트 파라미터 `moana.home`), 프로브의 호출 주소 제한은 `moana.allow`(`-Dmoana.allow`)입니다.
- `bin/moana.sh`가 읽는 환경 변수는 `MOANA_HOME`, `MOANA_JAR`, `MOANA_WAR`입니다.
- 패키지는 `io.sarc.moana`입니다. 외부 알림 클래스는 `io.sarc.moana.alarm.AlarmNotifier`를 구현합니다.
- 시작 로고, 사용법, 로그, 대시보드 안내문, 프로브 메시지의 이름이 moana입니다.

### 올릴 때 할 일
- 옛 이름은 더 이상 읽지 않습니다. `conf/iwms.conf`를 `conf/moana.conf`로 바꾸고, 실행 옵션의 `-Diwms.home`을 `-Dmoana.home`으로 바꿉니다.
- `alarm_notifier`에 적은 클래스는 `io.sarc.moana.alarm.AlarmNotifier`로 다시 컴파일합니다.
- 프로브(`wasCheck.jsp`, `jmon.war`)를 새 파일로 다시 배포하고, `iwms.allow`를 `moana.allow`로 바꿉니다. 옛 프로브가 막은 응답(403)은 `DENIED`가 아니라 `DOWN`으로 보일 수 있습니다.

### Tested
- 모의 서버 테스트 108개(JDK 8과 실제 Java 5), 대시보드 테스트 43개.

## v1.1.3 (2026-12-04)

장애 때 "어느 수치가 먼저 변했고 어느 서버부터 봐야 하나"와 "어느 JDBC 풀이 되풀이해 차나"에 답합니다. 에이전트가 이미 남기는 성능 로그와 이력만 읽고, 수집 방식은 바꾸지 않았습니다.

### Added
- 장애 이력과 타임라인: `java -jar iwms.jar incidents`, `timeline <TYPE> <ID>`, 대시보드의 Incidents 메뉴. 장애 알람부터 복구까지를 한 건으로 묶고,
  장애 15분 전부터 복구 5분 뒤까지 그 대상과 같은 그룹, 같은 `system_code`의 웹서버와 WAS가 어떤 순서로 변했는지 보여줍니다.
  스레드, 풀, 힙이 90%와 100%에 처음 닿은 시각, 초당 요청이나 응답 중 연결이 평소의 2배가 된 시각, Apache 유휴 워커가 0이 된 시각, 수치가 끊긴 시각입니다.
  대시보드는 대상별 차트와 순서표로 그립니다.
- 반복 포화 JDBC 풀 순위: `java -jar iwms.jar pools`, 대시보드의 JDBC Pools 메뉴. 포화 일수, 90% 이상 일수, 최장 연속 포화, 포화 합계,
  2일 이상 포화된 시간대, 최고 사용. 수치가 없던 시간은 연속 포화에 넣지 않습니다.
- 에이전트가 장애 뒤 정상으로 돌아오면 이력(`logs/error`)에 `RECOVER`를 남깁니다. 복구 알람을 끈 경우(`is_alarm_auto_recover=false`)에도 남깁니다.

### 바꿀 설정
- 타임라인에서 함께 볼 웹서버와 WAS는 `targets.conf`에서 같은 `system_code`로 묶습니다. 따로 지정하지 않으면 장애 대상만 보여줍니다.

### Tested
- 모의 서버 테스트 108개(JDK 8과 실제 Java 5), 대시보드 테스트 43개. 지어낸 일주일치 로그로 장애 순서, 응답 없는 구간, 풀 순위와 끊긴 구간 처리를 확인했습니다.
- Docker Tomcat 8.5를 멈췄다 다시 띄워 에이전트의 `RECOVER` 기록, `incidents`의 장애 구간, `timeline`의 응답 없는 구간을 확인했습니다.

## v1.1.2 (2026-12-04)

서버가 죽은 것과 프로브만 없거나 막힌 것을 구분합니다. 대상을 넣은 뒤 바로 확인하는 `check` 명령을 더했습니다.

### Added
- `java -jar iwms.jar check [그룹|id]`: 모든 대상에 에이전트와 같은 요청을 한 번 보내 응답하는지, 안 하면 이유(접속 거부, 시간 초과, 404, 403, 풀 점검 실패)를 한 줄로 보여줍니다.
  상태, 로그, 알람을 남기지 않습니다. 모두 응답하면 종료 코드 0, 아니면 1입니다.
- 대시보드 Last Status와 `status` 명령에 `NOPROBE`(서버는 응답하지만 프로브나 상태 페이지가 없음, 404)와 `DENIED`(프로브나 상태 페이지가 감시 서버를 막음, 403)를 따로 보여줍니다.
  예전에는 둘 다 `DOWN`이어서 서버를 재기동하러 가기 쉬웠습니다. 툴팁에 할 일이 나옵니다. 에이전트의 상태 값과 알람은 그대로입니다.

### Changed
- 대시보드 목록의 Last Status 칸을 56px에서 64px로 넓혔습니다.

### Tested
- 모의 서버 테스트 95개(JDK 8과 실제 Java 5), 대시보드 테스트 35개.
- Docker Tomcat 8.5에서 `check`: 프로브 허용(`OK`), 기본 차단(`DENIED`), 없는 경로(`NOPROBE`), 닫힌 포트(`DOWN`).
- 공용 시험 환경 15대(Tomcat 9, JBoss 4.2부터 EAP 6.2, WebLogic 8.1, 9.2, 10.3.6, JEUS 5와 6, WebSphere 8.5.5와 9.0.5) 전수 테스트: 프로브, 에이전트, 대시보드 항목 모두 통과(1.1.1로 시험, 이번 변경은 프로브와 수집을 바꾸지 않습니다).

## v1.1.1 (2026-12-03)

대시보드를 외부에 열기 전에 막아야 할 접근 경로를 막았습니다. 프로브의 기본 접근 허용과 대시보드 계정의 비밀번호 형식이 바뀌므로, 올리기 전에 아래 "바꿀 설정"을 확인하십시오.

### Security
- 대시보드의 모든 요청에 로그인 세션이 있어야 합니다(로그인 화면과 정적 파일 제외). 최근 장애 띠, 행의 수치, 풀 화면 등이 로그인 없이 열리던 문제를 막았습니다.
- 행의 수치, 프로브 화면, 풀 화면은 대상 id만 받고 주소와 관리 콘솔 계정은 서버가 `targets.conf`에서 찾습니다. 요청에 적은 주소로 대시보드 서버가 접속하던 문제(SSRF)와,
  WebLogic, JEUS, WebSphere의 콘솔 비밀번호가 화면 주소와 링크에 들어가 페이지 소스와 접근 로그에 남던 문제를 고쳤습니다. 대상이 돌려주는 리디렉션은 따라가지 않습니다.
- 풀 정보 삭제는 관리자(`sysop_yn = Y`)가 세션 토큰을 담아 POST로 보낼 때만 됩니다. 로그인 없이 GET 한 번으로 지울 수 있었습니다.
- 시스템 상세 화면의 시스템 이름과 코드, 모든 화면에 들어가는 그룹과 제품 코드, 로그인 화면의 주소 값을 검증하거나 이스케이프합니다(반사형 XSS).
- 프로브 `tomcat`, `jmon`, `jboss`, `jeus`, `websphere`는 `moana.allow`가 없으면 같은 서버에서 부를 때만 응답합니다. 예전에는 누구에게나 처리 중인 요청 주소와 접속 IP를 보여줬습니다.
  모두 열려면 `*`를 적습니다.
- 대시보드 계정 비밀번호를 솔트를 쓰는 PBKDF2-HMAC-SHA256(10만 번)으로 저장합니다. `java -jar iwms.jar passwd`가 `users.conf`에 적을 줄을 만듭니다. 예전 형식은 받지만 로그인 때 경고를 남깁니다.
- 대시보드 단독 실행은 기본으로 `127.0.0.1`에서만 받습니다. 다른 PC에서 볼 때는 HTTPS 프록시를 앞에 둡니다(`--address 0.0.0.0`으로 열 수 있습니다).

### Fixed
- 행의 풀 칸을 누르면 아무것도 열리지 않던 문제(풀 화면을 여는 함수가 없었습니다). 이제 그 대상의 풀 화면이 열립니다.
- 시스템 상세 화면의 Apache 상태 링크가 `/server=status`로 잘못되어 있던 문제, 여러 사람이 동시에 열면 화면 값이 섞이던 문제.
- 쓰이지 않던 화면 `view_url_check.jsp`, `iWMSViewIHS.jsp`를 지웠습니다.

### 바꿀 설정
- 각 WAS의 프로브에 감시 서버(와 대시보드 서버)의 주소를 `moana.allow`로 적습니다. 적지 않으면 에이전트가 403(`403_권한오류`)을 받습니다.
- `conf/users.conf`의 비밀번호를 `java -jar iwms.jar passwd`가 만든 줄로 바꿉니다.
- 대시보드를 다른 PC에서 보려면 HTTPS 프록시를 두거나 `--address`를 지정합니다.

### Tested
- 종단 테스트 78개(JDK 8, 실제 Java 5), 대시보드 접근 제어 테스트 35개(`tests/dashboard/run.sh`), Docker Tomcat 9.0 프로브 테스트 13개(`moana.allow` 기본 차단 포함), PBKDF2 결과를 RFC 테스트 값과 비교.

## v1.1.0 (2026-12-02)

최초 배포입니다.

### 들어 있는 것
- 에이전트 `iwms.jar`: WAS, 웹서버, URL, 관리 콘솔을 주기적으로 점검해 상태와 성능 수치를 파일에 남기고 장애와 복구를 알립니다.
  Java 5 이상에서 실행하고 외부 라이브러리와 DB가 필요 없습니다.
  - 명령: `start`(모든 대상을 한 프로세스에서 감시), `was`, `web`, `url`, `list`, `status`, `export`, `console`, `-v`
  - `status`: 대상별 마지막 점검 결과 표. 종료 코드 0은 모두 정상, 1은 비정상 있음, 2는 결과 없음, 3은 수집 지연만 있음.
    마지막 점검이 점검 주기의 2배에 1분을 더한 시간보다 오래된 대상은 `STALE`과 마지막 정상 시각을 붙입니다(대시보드도 같은 기준).
  - `export`: 상태, 장애 이력, 알람, 성능, 대상 목록을 CSV나 JSON으로 내보냅니다(`--format`, `--days`, `--group`, `--out`)
- 대시보드 `iwms-dashboard.war`: 에이전트가 남긴 파일을 읽어 그룹과 제품별 목록, 수치, 최근 장애를 보여주는 웹 화면.
  `java -jar iwms-dashboard.war`(또는 `bin/iwms.sh dashboard`)로 WAS 없이 띄우거나(Java 8 이상, 내장 Tomcat 9), 같은 파일을 Servlet 3.0 컨테이너에 올립니다(Java 6 이상).
- 감시 대상에 배포하는 `wasCheck.jsp`: WebLogic 6/8/9/12, JBoss AS 4.2-7.1과 EAP 4.3-6, WebSphere 8.5/9.0, JEUS 5/6, Tomcat용. Tomcat 7 이상은 `checkwas/tomcat`
- `jmon.war`(`checkwas/jmon`): JSP를 배포할 수 없는 Tomcat 7 이상에 `wasCheck.jsp` 대신 배포하는 서블릿. `tomcat`과 같은 값을 돌려줍니다.
- 설정 예제(`conf/*.example`), 실행 스크립트(`bin/iwms.sh`), 알람 연동 예시(`examples/alarm/`), 실제 실행 결과 샘플(`samples/`)

### 동작
- 대시보드는 예제 계정의 공개된 비밀번호(`changeme`)로는 로그인을 거부합니다. `conf/users.conf`에서 바꿔야 합니다.
- 감시 대상은 `conf/targets.conf`, 백업 시간대는 `conf/schedule.conf`, 대시보드 사용자는 `conf/users.conf`에 적습니다. 설정 파일은 실행 중에 바꿔도 반영됩니다. `targets.conf`는 추가, 삭제, 수정된 대상만 시작, 중지, 재시작하고 나머지는 그대로 두며, `moana.conf`의 점검 주기는 다음 점검부터 바뀝니다.
- 마지막 점검 결과는 `data/status/`, 알람과 임계치 이력은 `logs/error/`, 알람은 `logs/alarm/`, 성능 수치는 `logs/perf/`, 스레드 상세는 `logs/thrd/`에 텍스트로 남깁니다.
- 알람을 외부로 보내려면 `alarm_command`에 실행할 명령을 적거나, `alarm_notifier`에 `io.sarc.moana.alarm.AlarmNotifier`를 구현한 클래스 이름을 적습니다. 적지 않으면 알람 로그만 남깁니다.
- 스레드와 JDBC 풀 사용 수에 대상별 임계치를 걸 수 있고, 백업 시간대 안에서는 알람을 내지 않고 이력만 남깁니다.

### Tested
- JDK 8과 실제 Java 5(Sun JRE 1.5.0_14)에서 종단 테스트 77개: 모의 서버로 정상, 503, 복구, 백업 시간대, 대시보드 조회, 재기동, 사용자 정의 알림 클래스, 스레드와 JDBC 임계치(한 점검에서 함께 넘는 경우 포함), URL 404, 실행 중 설정 변경(대상 추가, 삭제, 수정과 moana.conf), 수집 지연, WebLogic 풀 다운, 관리 콘솔, 내보내기 확인
- 실제 서버: Tomcat 7.0.109, 8.5, 9.0(`tomcat`과 `jmon`으로 힙, 스레드, JDBC 풀, 스레드 상세), Tomcat 9.0.98(임계치 알람, 다운과 복구, 대시보드 각 화면), Tomcat 9.0.124(다른 앱과 같은 이름의 풀이 여럿인 서버, 스레드와 JDBC 임계 동시 초과, URL 404, 다운과 복구), 대시보드 단독 실행(Java 8, 17. Java 7에서는 안내 후 종료), WebLogic 8.1 SP6, 9.2 MP3, 10.3.6(힙, 스레드, JDBC 풀, 풀 다운 알람과 복구, 스레드 상세), JEUS 5.0 Fix#27, 6.0 Fix#5(힙, 웹 리스너 스레드, JDBC 풀, 스레드 상세), WebSphere 8.5.5.31, 9.0.5.29(힙, WebContainer 스레드, JDBC 풀, 임계치 알람과 복구), JBoss AS 4.2.2, 5.1.0, 6.1.0, 7.1.0, EAP 4.3.0 CP09, 6.1.0, 6.2.0(힙, 커넥터 스레드, JDBC 풀, 스레드 상세), Apache httpd 2.4.67, Nginx
- WebLogic 6.1과 12.1, JBoss 4.0, 4.1, WildFly와 EAP 7 이상, WebSphere 8.5 미만, JEUS 7 이상, LENA, iPlanet은 실제 서버로 확인하지 못했습니다.
