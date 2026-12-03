# 릴리스 노트

버전 번호는 버그 수정이면 끝자리, 기능이나 동작이 바뀌면 가운데 자리를 올립니다.

## v1.1.1 (2026-12-03)

대시보드를 외부에 열기 전에 막아야 할 접근 경로를 막았습니다. 프로브의 기본 접근 허용과 대시보드 계정의 비밀번호 형식이 바뀌므로, 올리기 전에 아래 "바꿀 설정"을 확인하십시오.

### Security
- 대시보드의 모든 요청에 로그인 세션이 있어야 합니다(로그인 화면과 정적 파일 제외). 최근 장애 띠, 행의 수치, 풀 화면 등이 로그인 없이 열리던 문제를 막았습니다.
- 행의 수치, 프로브 화면, 풀 화면은 대상 id만 받고 주소와 관리 콘솔 계정은 서버가 `targets.conf`에서 찾습니다. 요청에 적은 주소로 대시보드 서버가 접속하던 문제(SSRF)와,
  WebLogic, JEUS, WebSphere의 콘솔 비밀번호가 화면 주소와 링크에 들어가 페이지 소스와 접근 로그에 남던 문제를 고쳤습니다. 대상이 돌려주는 리디렉션은 따라가지 않습니다.
- 풀 정보 삭제는 관리자(`sysop_yn = Y`)가 세션 토큰을 담아 POST로 보낼 때만 됩니다. 로그인 없이 GET 한 번으로 지울 수 있었습니다.
- 시스템 상세 화면의 시스템 이름과 코드, 모든 화면에 들어가는 그룹과 제품 코드, 로그인 화면의 주소 값을 검증하거나 이스케이프합니다(반사형 XSS).
- 프로브 `tomcat`, `jmon`, `jboss`, `jeus`, `websphere`는 `iwms.allow`가 없으면 같은 서버에서 부를 때만 응답합니다. 예전에는 누구에게나 처리 중인 요청 주소와 접속 IP를 보여줬습니다.
  모두 열려면 `*`를 적습니다.
- 대시보드 계정 비밀번호를 솔트를 쓰는 PBKDF2-HMAC-SHA256(10만 번)으로 저장합니다. `java -jar iwms.jar passwd`가 `users.conf`에 적을 줄을 만듭니다. 예전 형식은 받지만 로그인 때 경고를 남깁니다.
- 대시보드 단독 실행은 기본으로 `127.0.0.1`에서만 받습니다. 다른 PC에서 볼 때는 HTTPS 프록시를 앞에 둡니다(`--address 0.0.0.0`으로 열 수 있습니다).

### Fixed
- 행의 풀 칸을 누르면 아무것도 열리지 않던 문제(풀 화면을 여는 함수가 없었습니다). 이제 그 대상의 풀 화면이 열립니다.
- 시스템 상세 화면의 Apache 상태 링크가 `/server=status`로 잘못되어 있던 문제, 여러 사람이 동시에 열면 화면 값이 섞이던 문제.
- 쓰이지 않던 화면 `view_url_check.jsp`, `iWMSViewIHS.jsp`를 지웠습니다.

### 바꿀 설정
- 각 WAS의 프로브에 감시 서버(와 대시보드 서버)의 주소를 `iwms.allow`로 적습니다. 적지 않으면 에이전트가 403(`403_권한오류`)을 받습니다.
- `conf/users.conf`의 비밀번호를 `java -jar iwms.jar passwd`가 만든 줄로 바꿉니다.
- 대시보드를 다른 PC에서 보려면 HTTPS 프록시를 두거나 `--address`를 지정합니다.

### Tested
- 종단 테스트 78개(JDK 8, 실제 Java 5), 대시보드 접근 제어 테스트 35개(`tests/dashboard/run.sh`), Docker Tomcat 9.0 프로브 테스트 13개(`iwms.allow` 기본 차단 포함), PBKDF2 결과를 RFC 테스트 값과 비교.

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
- 감시 대상에 배포하는 `wasCheck.jsp`: WebLogic 6/8/9/12, JBoss AS 4.2~7.1과 EAP 4.3~6, WebSphere 8.5/9.0, JEUS 5/6, Tomcat용. Tomcat 7 이상은 `checkwas/tomcat`
- `jmon.war`(`checkwas/jmon`): JSP를 배포할 수 없는 Tomcat 7 이상에 `wasCheck.jsp` 대신 배포하는 서블릿. `tomcat`과 같은 값을 돌려줍니다.
- 설정 예제(`conf/*.example`), 실행 스크립트(`bin/iwms.sh`), 알람 연동 예시(`examples/alarm/`), 실제 실행 결과 샘플(`samples/`)

### 동작
- 대시보드는 예제 계정의 공개된 비밀번호(`changeme`)로는 로그인을 거부합니다. `conf/users.conf`에서 바꿔야 합니다.
- 감시 대상은 `conf/targets.conf`, 백업 시간대는 `conf/schedule.conf`, 대시보드 사용자는 `conf/users.conf`에 적습니다. 설정 파일은 실행 중에 바꿔도 반영됩니다. `targets.conf`는 추가, 삭제, 수정된 대상만 시작, 중지, 재시작하고 나머지는 그대로 두며, `iwms.conf`의 점검 주기는 다음 점검부터 바뀝니다.
- 마지막 점검 결과는 `data/status/`, 알람과 임계치 이력은 `logs/error/`, 알람은 `logs/alarm/`, 성능 수치는 `logs/perf/`, 스레드 상세는 `logs/thrd/`에 텍스트로 남깁니다.
- 알람을 외부로 보내려면 `alarm_command`에 실행할 명령을 적거나, `alarm_notifier`에 `iwms.alarm.AlarmNotifier`를 구현한 클래스 이름을 적습니다. 적지 않으면 알람 로그만 남깁니다.
- 스레드와 JDBC 풀 사용 수에 대상별 임계치를 걸 수 있고, 백업 시간대 안에서는 알람을 내지 않고 이력만 남깁니다.

### Tested
- JDK 8과 실제 Java 5(Sun JRE 1.5.0_14)에서 종단 테스트 77개: 모의 서버로 정상, 503, 복구, 백업 시간대, 대시보드 조회, 재기동, 사용자 정의 알림 클래스, 스레드와 JDBC 임계치(한 점검에서 함께 넘는 경우 포함), URL 404, 실행 중 설정 변경(대상 추가, 삭제, 수정과 iwms.conf), 수집 지연, WebLogic 풀 다운, 관리 콘솔, 내보내기 확인
- 실제 서버: Tomcat 7.0.109, 8.5, 9.0(`tomcat`과 `jmon`으로 힙, 스레드, JDBC 풀, 스레드 상세), Tomcat 9.0.98(임계치 알람, 다운과 복구, 대시보드 각 화면), Tomcat 9.0.124(다른 앱과 같은 이름의 풀이 여럿인 서버, 스레드와 JDBC 임계 동시 초과, URL 404, 다운과 복구), 대시보드 단독 실행(Java 8, 17. Java 7에서는 안내 후 종료), WebLogic 8.1 SP6, 9.2 MP3, 10.3.6(힙, 스레드, JDBC 풀, 풀 다운 알람과 복구, 스레드 상세), JEUS 5.0 Fix#27, 6.0 Fix#5(힙, 웹 리스너 스레드, JDBC 풀, 스레드 상세), WebSphere 8.5.5.31, 9.0.5.29(힙, WebContainer 스레드, JDBC 풀, 임계치 알람과 복구), JBoss AS 4.2.2, 5.1.0, 6.1.0, 7.1.0, EAP 4.3.0 CP09, 6.1.0, 6.2.0(힙, 커넥터 스레드, JDBC 풀, 스레드 상세), Apache httpd 2.4.67, Nginx
- WebLogic 6.1과 12.1, JBoss 4.0, 4.1, WildFly와 EAP 7 이상, WebSphere 8.5 미만, JEUS 7 이상, LENA, iPlanet은 실제 서버로 확인하지 못했습니다.
