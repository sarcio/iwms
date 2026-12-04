#!/bin/sh
# Example alarm command for moana: put the command that sends SMS or messages at your site here.
#
#   conf/moana.conf:   alarm_command=/opt/moana/bin/send-alarm.sh
#
# moana runs it once per alarm:  send-alarm.sh <level> <message> [-phone=<number>|<number>]
#   level   0 recover, 1 info, 2 minor, 3 major, 4 critical
#   message one word without spaces, for example
#           [1등급:SALES:9.0]_http://192.0.2.12:8080(ord-was02:order_21_8080)_WAS_DOWN(접속불가)_Tomcat-점검후_담당자(정/부):홍길동/임꺽정_Call!
#   -phone  only for POOL_DOWN alarms when is_alarm_send_sms=true (numbers from conf/sms.xml)
#
# This example keeps a line per alarm and shows where to call an SMS gateway or a messenger.
# It must return quickly: the monitoring thread of the target waits for it.
LEVEL=$1
MESSAGE=$2
PHONES=${3#-phone=}

case "$LEVEL" in
  0) NAME=RECOVER ;;
  1) NAME=INFO ;;
  2) NAME=MINOR ;;
  3) NAME=MAJOR ;;
  4) NAME=CRITICAL ;;
  *) NAME=$LEVEL ;;
esac

echo "$(date '+%Y-%m-%d %H:%M:%S') $NAME $MESSAGE ${PHONES:+phones=$PHONES}" >> "${ALARM_OUT:-/tmp/moana-alarm.out}"

# Info alarms stay in the file; the rest go out.
[ "$LEVEL" = 1 ] && exit 0

# Messenger webhook (uncomment and set the URL):
# curl -fsS -m 5 -H 'Content-Type: application/json' \
#   --data "{\"text\": \"[$NAME] $MESSAGE\"}" "$MOANA_WEBHOOK_URL" > /dev/null

# SMS gateway command of your site, one call per number:
# for p in $(echo "$PHONES" | tr '|' ' '); do sms-send "$p" "[$NAME] $MESSAGE"; done

exit 0
