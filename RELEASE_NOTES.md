# 릴리스 노트

버전 번호는 버그 수정이면 끝자리, 기능이나 동작이 바뀌면 가운데 자리를 올립니다.

## Unreleased

### Added
- `jmon.war`(`wascheck/jmon`): `wascheck/tct9/wasCheck.jsp`와 같은 값을 돌려주는 서블릿. JSP를 배포할 수 없는 Tomcat 7 이상용입니다.
  `./build.sh jmon`(또는 `dashboard`)으로 `dist/jmon.war`를 만듭니다. 2019년의 jmon 2.02를 대신합니다.
- `tests/tomcat/run.sh`: Docker의 실제 Tomcat에서 `tct9`와 `jmon`이 같은 값을 내는지 확인합니다.

### Changed
- `wascheck/tct9`의 대상을 Tomcat 8 이상에서 Tomcat 7 이상으로 넓혔습니다(동작은 그대로이고 제목의 문구만 바뀌었습니다).

### Fixed
- 풀이 2개 이상이고 응답 줄이 공백 없이 끝나면 마지막 풀을 읽지 못하던 문제. JDBC 임계치(`was_jdbc_alert_limit`)를 켠 대상은
  NullPointerException 때문에 `WAS_DOWN(Other_Error)`로 잘못 알렸고, 풀 다운 알람의 풀 현황도 만들지 못했습니다.

### Tested
- JDK 8과 실제 Java 5(Sun JRE 1.5.0_14)에서 종단 테스트 61개(풀 2개에 JDBC 임계치를 켠 대상 2개 추가)
- Tomcat 7.0.109, 8.5, 9.0(Docker)에서 `tct9`와 `jmon` 비교 11개씩

## v1.1.0 (2026-12-01)

DB 없이 파일만으로 동작하게 바꿨습니다. 이전 버전(1.0.6)은 감시 대상, 상태, 성능, 백업 스케줄, 대시보드 사용자를 DB에서 읽고 써서
그 DB 없이는 에이전트도 대시보드도 실행할 수 없었습니다. 감시 로직과 대시보드 화면은 그대로 두고 데이터 구조만 바꿨습니다.

### Changed
- 감시 대상을 `conf/targets.conf`에서 읽습니다(`[was <id>]`, `[con <id>]`, `[web <id>]`, `[url <id>]`). 키는 1.0.6 목록 뷰의 컬럼 이름입니다.
- 마지막 점검 결과를 `data/status/`에(줄마다 `키=값`인 UTF-8 텍스트), 알람과 임계치, 백업 시간대 이력을 `logs/error/error.log.<날짜>`에, 발견한 JDBC 풀을 `data/ds/`에 남깁니다.
- 백업 시간대를 `conf/schedule.conf`에서 읽습니다.
- 성능 수치와 스레드 상세는 DB에 넣지 않고 원래 함께 남기던 `logs/perf/`, `logs/thrd/`만 씁니다. `is_save_perfdata_to_db` 설정은 없어졌습니다.
- 대시보드의 목록 조회(WAS, 웹, 관리 콘솔, URL, 업무 시스템, 최근 장애, JDBC 풀)를 `iwms.store.Views`가 대상 설정과 상태 파일로 만들어 줍니다.
  컬럼 이름이 같아 화면과 조회 클래스의 컬럼 처리 코드는 그대로입니다. 사용자는 `conf/users.conf`에서 읽습니다(비밀번호는 `sha256:<해시>` 또는 평문).
- 외부 알림을 `iwms.alarm.AlarmNotifier` 인터페이스로 분리했습니다. 기본 구현은 `alarm_command`의 명령을 실행하고,
  `alarm_notifier`에 클래스 이름을 적으면 직접 만든 구현을 씁니다. 지정하지 않으면 알람 로그만 남깁니다(1.0.6은 `plog plog1` 고정).
- 알람 로그 형식이 `시각^plog plog1 <등급> <메시지>`에서 `시각^<등급>^<메시지>[^<전화번호>]`로 바뀌었습니다. 콘솔은 두 형식을 모두 읽습니다.
- 홈 디렉터리는 `-Diwms.home`(기본: 현재 디렉터리), 설정 파일은 `conf/iwms.conf`입니다. 파일이 바뀌면 다시 읽습니다.
  대시보드는 `-Diwms.home` 또는 `web.xml`의 `iwms.home`으로 같은 홈을 읽습니다.
- 그룹 이름과 특정 IP에 따라 달라지던 DB 계정, 알람 문구, 대시보드의 고정 그룹 목록, 외부 사이트 주소를 없앴습니다.
  그룹 목록은 `targets.conf`에서 만들고, 담당자 문구는 `was_admin_1`, `was_admin_2`가 있으면 붙습니다.
- 외부 라이브러리가 에이전트에는 필요 없고, 대시보드에는 log4j와 JSTL만 들어갑니다(DB 드라이버, 커넥션 풀, 메일 라이브러리 제거).

### Added
- `java -jar iwms.jar <명령>`: `start`(모든 대상을 한 프로세스에서 감시), `was`, `web`, `url`, `list`, `status`, `console`, `-v`
- `status`: 대상별 마지막 점검 결과 표. 종료 코드 0은 모두 정상, 1은 비정상 있음, 2는 결과 없음
- `export`: 상태, 장애 이력, 알람, 성능, 대상 목록을 CSV나 JSON으로 내보냅니다(`--format`, `--days`, `--group`, `--out`)
- 알람 연동 예시(`examples/alarm/`)와 실제 실행 결과 샘플(`samples/`)
- `wasCheck.jsp` 제품별 원본 12종(WebLogic 6/8/9/12, JBoss 4/5/6, WebSphere, JEUS, Tomcat)과 Tomcat 8 이상용(`wascheck/tct9`)
- 설정 예제(`conf/*.example`), 실행 스크립트(`bin/iwms.sh`)
- 실패 상태도 점검할 때마다 상태 파일에 반영합니다(1.0.6은 알람을 낼 때만 DB를 갱신).

### Fixed
- 백업 스케줄의 DB 작업 시간대 판정이 호출되지 않아 동작하지 않던 문제
- Apache 2.4의 상태 페이지에서 트래픽과 유휴 워커 값을 잘못 자르던 문제(`Total Duration`, `workers gracefully restarting` 항목)
- 로그 디렉터리가 없으면 실행 로그, 알람 로그, 점검 로그, 스레드 로그를 쓰지 못하던 문제
- URL 감시가 상태를 저장할 때마다 NullPointerException이 나던 문제, 대상이 없으면 프로세스를 끝내던 동작
- 처음 실행하는 대상마다 스냅샷이 없어 NullPointerException이 로그에 남던 문제
- 알람 명령을 실행하지 못하면 NullPointerException이 나던 문제
- 전화번호가 없는 담당자가 있으면 알람에 `-phone=null`이 붙던 문제
- 담당자 문구에서 `call_to` 유무 조건이 뒤바뀌어 있던 문제
- 인자 없이 실행하면 ArrayIndexOutOfBoundsException이 나던 문제, `sms.xml`이 없으면 시작하지 못하던 문제
- 대시보드: 로그인하지 않고 화면을 열면 500 오류가 나던 문제, 최근 장애 조회가 결과를 돌려주지 않던 문제
- 대시보드 로그가 실행 위치의 `iwms.log`에 DEBUG 수준으로 중복되어 쌓이던 것을 서버의 `logs/iwms-dashboard.log`에 INFO 수준으로 남깁니다
- 여러 대상이 동시에 시작할 때 로그 디렉터리 생성이 충돌하면 그 대상의 성능 로그가 열리지 않던 문제
- 콘솔이 입력이 끝나면(Ctrl-D, 파이프 입력) NullPointerException으로 끝나던 문제
- `was_retry_interval_ms`, `web_retry_interval_ms`가 10000 이하이면 말없이 무시하던 것을 1000 이상이면 받고, 잘못된 값은 이유를 출력합니다

### Removed
- 대시보드의 제품 로고 이미지(상단 메뉴는 제품 이름 글자로 표시)와 로그인 화면의 템플릿 그림
- `iwms.ExportList`(DB의 목록을 텍스트로 내보내던 도구), `MailUtil`(쓰이지 않던 메일 발송)
- 대시보드의 Tomcat 데이터소스 설정, 로그인 화면의 외부 등록 링크와 공지

### Tested
- JDK 8과 실제 Java 5(Sun JRE 1.5.0_14)에서 종단 테스트 58개: 모의 서버로 정상, 503, 복구, 백업 시간대(`was`, `web`, `db`), 대시보드 조회, 재기동, 사용자 정의 알림 클래스, 스레드 임계치, WebLogic 풀 다운과 전화번호, 관리 콘솔, 내보내기 확인
- 실제 서버: Tomcat 9.0.98(`tct9`로 힙, 스레드, JDBC 풀, 임계치 알람, 다운과 복구), Apache httpd 2.4.67, Nginx, 대시보드(Tomcat 9.0.98에 배포해 각 화면 확인)
- WebLogic, JBoss, WebSphere, JEUS, LENA, iPlanet은 실제 서버로 검증하지 못했습니다.
