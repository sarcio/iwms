#!/bin/sh
# Runs i-WMS with the directory above bin/ as the home directory (conf/, logs/, out/, data/).
#   bin/iwms.sh start                  run the agent in the foreground
#   bin/iwms.sh status
#   bin/iwms.sh dashboard [--port N]   run the dashboard on its own (Java 8+), no servlet container needed
# IWMS_HOME, IWMS_JAR, IWMS_WAR and JAVA_OPTS can be set in the environment.
HOME_DIR=${IWMS_HOME:-$(cd "$(dirname "$0")/.." && pwd)}
JAVA=${JAVA_HOME:+$JAVA_HOME/bin/}java
if [ "$1" = "dashboard" ]; then
  shift
  WAR=${IWMS_WAR:-$HOME_DIR/iwms-dashboard.war}
  [ -f "$WAR" ] || WAR=$HOME_DIR/dist/iwms-dashboard.war
  exec "$JAVA" $JAVA_OPTS -jar "$WAR" --home "$HOME_DIR" "$@"
fi
JAR=${IWMS_JAR:-$HOME_DIR/iwms.jar}
[ -f "$JAR" ] || JAR=$HOME_DIR/dist/iwms.jar
exec "$JAVA" $JAVA_OPTS -Diwms.home="$HOME_DIR" -jar "$JAR" "$@"
