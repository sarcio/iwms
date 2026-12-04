#!/bin/sh
# Runs moana with the directory above bin/ as the home directory (conf/, logs/, out/, data/).
#   bin/moana.sh start                  run the agent in the foreground
#   bin/moana.sh status
#   bin/moana.sh dashboard [--port N]   run the dashboard on its own (Java 8+), no servlet container needed
# MOANA_HOME, MOANA_JAR, MOANA_WAR and JAVA_OPTS can be set in the environment.
HOME_DIR=${MOANA_HOME:-$(cd "$(dirname "$0")/.." && pwd)}
JAVA=${JAVA_HOME:+$JAVA_HOME/bin/}java
if [ "$1" = "dashboard" ]; then
  shift
  WAR=${MOANA_WAR:-$HOME_DIR/moana-dashboard.war}
  [ -f "$WAR" ] || WAR=$HOME_DIR/dist/moana-dashboard.war
  exec "$JAVA" $JAVA_OPTS -jar "$WAR" --home "$HOME_DIR" "$@"
fi
JAR=${MOANA_JAR:-$HOME_DIR/moana.jar}
[ -f "$JAR" ] || JAR=$HOME_DIR/dist/moana.jar
exec "$JAVA" $JAVA_OPTS -Dmoana.home="$HOME_DIR" -jar "$JAR" "$@"
