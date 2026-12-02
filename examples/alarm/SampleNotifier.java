import iwms.alarm.Alarm;
import iwms.alarm.AlarmNotifier;

import java.io.FileWriter;
import java.io.PrintWriter;

/**
 * Example AlarmNotifier: the Java way to deliver alarms, instead of alarm_command.
 *
 * <pre>
 * javac -cp iwms.jar -d notifier SampleNotifier.java
 * conf/iwms.conf:   alarm_notifier=SampleNotifier
 * java -Diwms.home=/opt/iwms -cp iwms.jar:notifier iwms.Main start
 * </pre>
 *
 * send is called by the thread that monitors the target, possibly by several threads at once:
 * keep it short and thread safe. An exception is written to the instance log and monitoring goes on.
 */
public class SampleNotifier implements AlarmNotifier {
	private static final String OUT = System.getProperty("sample.notifier.out", "/tmp/iwms-notifier.out");

	public void send(Alarm alarm) throws Exception {
		// Info alarms are not forwarded.
		if ( alarm.getLevel() == Alarm.INFO )
			return;

		String line = alarm.getLevelName() + " " + alarm.getMessage();

		// alarm.getPhones(): "010-0000-0001|010-0000-0002" or null. Call the SMS gateway of your site here.
		if ( alarm.getPhones() != null )
			line = line + " phones=" + alarm.getPhones();

		synchronized ( SampleNotifier.class ) {
			PrintWriter pw = new PrintWriter(new FileWriter(OUT, true));
			try {
				pw.println(line);
			} finally {
				pw.close();
			}
		}
	}
}
