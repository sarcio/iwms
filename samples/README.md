# samples

가상의 회사 sarc 설정으로 에이전트를 실제로 실행해 얻은 출력입니다(주소만 문서용 IP로 바꿈).
영업본부(`SALES`)의 주문관리 WAS 두 대 가운데 `ord-was02`는 내려가 있고, `ord-was01`은 잠시 503을 내다가 복구되는 상황입니다.

| 파일 | 실제 위치 | 내용 |
|---|---|---|
| `status.txt` | `java -jar moana.jar status` 출력 | 대상별 마지막 점검 결과 |
| `alarm.log` | `logs/alarm/alarm.log.<날짜>` | 알람. `시각^등급^메시지`. 등급 3 주요, 4 심각(같은 장애가 누적됨), 1 정보(503은 기본 정보 등급), 0 복구 |
| `error.log` | `logs/error/error.log.<날짜>` | 알람과 임계치 이력. `시각^종류^유형^id^ip^port^상태^누적횟수^부가정보` |
| `check.log` | `logs/check/check.log.<날짜>` | 점검 실패 원인 |
| `perf.log.was` | `logs/perf/<연월>/TCT/SALES/<ip>_<port>_<id>/` | WAS 성능: 힙 여유/최대, 스레드 사용/최대, JDBC 풀별 사용/최대 |
| `perf.log.web.apache` | `logs/perf/<연월>/APA/SALES/...` | Apache: 총 접근 수, 트래픽, 유휴 워커 |
| `perf.log.web.nginx` | `logs/perf/<연월>/NGX/LOGIS/...` | Nginx: 활성 연결, accepts, handled, requests, reading, writing, waiting |
| `WAS-1.status`, `WAS-2.status` | `data/status/WAS/<id>.status` | 정상 대상과 다운 대상의 상태 파일 |

알람을 외부로 보내는 예시는 [../examples/alarm](../examples/alarm)에 있습니다.
