# 릴리스 노트

버전 번호는 버그 수정이면 끝자리, 기능이나 동작이 바뀌면 가운데 자리를 올립니다.

## v1.1.0 (2026-12-02)

최초 배포입니다.

### 들어 있는 것
- 에이전트 `iwms.jar`: WAS, 웹서버, URL, 관리 콘솔을 주기적으로 점검해 상태와 성능 수치를 파일에 남기고 장애와 복구를 알립니다.
  Java 5 이상에서 실행하고 외부 라이브러리와 DB가 필요 없습니다.
  - 명령: `start`(모든 대상을 한 프로세스에서 감시), `was`, `web`, `url`, `list`, `status`, `export`, `console`, `-v`
  - `status`: 대상별 마지막 점검 결과 표. 종료 코드 0은 모두 정상, 1은 비정상 있음, 2는 결과 없음
  - `export`: 상태, 장애 이력, 알람, 성능, 대상 목록을 CSV나 JSON으로 내보냅니다(`--format`, `--days`, `--group`, `--out`)
- 대시보드 `iwms-dashboard.war`: 에이전트가 남긴 파일을 읽어 그룹과 제품별 목록, 수치, 최근 장애를 보여주는 웹 화면(Servlet 3.0 컨테이너, Java 6 이상)
- 감시 대상에 배포하는 `wasCheck.jsp`: WebLogic 6/8/9/12, JBoss 4/5/6, WebSphere, JEUS, Tomcat용. Tomcat 7 이상은 `checkwas/tomcat`
- `jmon.war`(`checkwas/jmon`): JSP를 배포할 수 없는 Tomcat 7 이상에 `wasCheck.jsp` 대신 배포하는 서블릿. `tomcat`과 같은 값을 돌려줍니다.
- 설정 예제(`conf/*.example`), 실행 스크립트(`bin/iwms.sh`), 알람 연동 예시(`examples/alarm/`), 실제 실행 결과 샘플(`samples/`)

### 동작
- 감시 대상은 `conf/targets.conf`, 백업 시간대는 `conf/schedule.conf`, 대시보드 사용자는 `conf/users.conf`에 적습니다. 설정 파일이 바뀌면 다시 읽습니다.
- 마지막 점검 결과는 `data/status/`, 알람과 임계치 이력은 `logs/error/`, 알람은 `logs/alarm/`, 성능 수치는 `logs/perf/`, 스레드 상세는 `logs/thrd/`에 텍스트로 남깁니다.
- 알람을 외부로 보내려면 `alarm_command`에 실행할 명령을 적거나, `alarm_notifier`에 `iwms.alarm.AlarmNotifier`를 구현한 클래스 이름을 적습니다. 적지 않으면 알람 로그만 남깁니다.
- 스레드와 JDBC 풀 사용 수에 대상별 임계치를 걸 수 있고, 백업 시간대 안에서는 알람을 내지 않고 이력만 남깁니다.

### Tested
- JDK 8과 실제 Java 5(Sun JRE 1.5.0_14)에서 종단 테스트 61개: 모의 서버로 정상, 503, 복구, 백업 시간대, 대시보드 조회, 재기동, 사용자 정의 알림 클래스, 스레드와 JDBC 임계치, WebLogic 풀 다운, 관리 콘솔, 내보내기 확인
- 실제 서버: Tomcat 7.0.109, 8.5, 9.0(`tomcat`과 `jmon`으로 힙, 스레드, JDBC 풀, 스레드 상세), Tomcat 9.0.98(임계치 알람, 다운과 복구, 대시보드 각 화면), WebLogic 8.1 SP6, 9.2 MP3, 10.3.6(힙, 스레드, JDBC 풀, 풀 다운 알람과 복구, 스레드 상세), Apache httpd 2.4.67, Nginx
- WebLogic 6.1과 12.1, JBoss, WebSphere, JEUS, LENA, iPlanet은 실제 서버로 확인하지 못했습니다.
