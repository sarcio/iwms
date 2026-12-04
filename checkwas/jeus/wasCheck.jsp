<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" session="false"%>
<%@ page import="java.lang.management.*" %>
<%@ page import="javax.management.*" %>
<%@ page import="java.util.*" %>
<%--
  moana probe for JEUS 5 and 6 (checked on JEUS 5.0 Fix#27 and 6.0 Fix#5). Deploy as <context>/checkwas/wasCheck.jsp
  in the container to watch. It reads the MBeans of that container in the same JVM, so no JEUS address or port
  is needed.

  display=simple (what the agent requests) prints one line:
     memory:<free MB>/<max MB>  thread:<active>/<max> pool:<name>:<active>/<max> <name>:<active>/<max>
  memory  JVM heap
  thread  worker threads of the web listener whose port is listen_port (every web listener when there is no match)
  pool    JDBC connection pools of the container; needs console_id and console_pw (a JEUS account that may
          read the container, administrator for example). Omitted with poolcheck=NO, without an account, when
          the login fails, or when no pool has been used yet (JEUS creates a pool on its first lookup).

  display=THREAD (requested by the agent when the active thread count reaches was_thread_info_limit) prints
  one line per request in progress:
     Name=<thread> Request=<uri> Time=<elapsed>ms

  Otherwise the same figures are shown as a small page.
  Restrict access to the monitoring and dashboard servers: put their addresses in the context parameter
  moana.allow of WEB-INF/web.xml, for example
     <context-param><param-name>moana.allow</param-name><param-value>192.0.2.5,192.0.2.6</param-value></context-param>
--%>
<%!
	static MBeanServer jeusServer() {
		ArrayList servers = MBeanServerFactory.findMBeanServer(null);
		for ( int i = 0; i < servers.size(); i++ ) {
			MBeanServer s = (MBeanServer) servers.get(i);
			try {
				if ( s.queryNames(new ObjectName("JEUS:j2eeType=J2EEServer,*"), null).size() > 0 )
					return s;
			} catch ( Exception e ) {
			}
		}
		return null;
	}

	static Object attr(MBeanServer mbs, ObjectName on, String name) {
		try {
			return mbs.getAttribute(on, name);
		} catch ( Exception e ) {
			return null;
		}
	}

	// JEUS 6 has CPInfo.getActive(), JEUS 5 only getSize() (connections made) and getIdle()
	static long call(Object o, String method) {
		try {
			return num(o.getClass().getMethod(method, new Class[0]).invoke(o, new Object[0]));
		} catch ( Exception e ) {
			return -1;
		}
	}

	static long num(Object v) {
		try {
			return v == null ? -1 : Long.parseLong(v.toString());
		} catch ( Exception e ) {
			return -1;
		}
	}
%>
<%
	// Access restriction: the addresses allowed to call this page, separated by commas, in the context
	// parameter moana.allow of WEB-INF/web.xml (or as -Dmoana.allow=... of the JVM). An entry ending with a dot or
	// a colon is a prefix ("192.0.2." allows 192.0.2.x) and "*" allows everyone. Not set: only this host itself,
	// because the page shows the requests in progress and the addresses of their clients.
	String allow = application.getInitParameter("moana.allow");
	if ( allow == null || allow.trim().length() == 0 )
		allow = System.getProperty("moana.allow");
	if ( allow == null || allow.trim().length() == 0 )
		allow = "127.,::1,0:0:0:0:0:0:0:1";
	if ( !allow.trim().equals("*") ) {
		String client = request.getRemoteAddr();
		boolean allowed = false;
		String[] entries = allow.split(",");
		for ( int i = 0; i < entries.length; i++ ) {
			String e = entries[i].trim();
			if ( e.length() == 0 )
				continue;
			if ( e.equals(client) || ((e.endsWith(".") || e.endsWith(":")) && client.startsWith(e)) )
				allowed = true;
		}
		if ( !allowed ) {
			response.sendError(403, "not in moana.allow: put the address of the moana server in the context parameter moana.allow");
			return;
		}
	}

	String disp = request.getParameter("display");
	String port = request.getParameter("listen_port");
	String consoleId = request.getParameter("console_id");
	String consolePw = request.getParameter("console_pw");
	boolean poolCheck = !"NO".equals(request.getParameter("poolcheck"));

	MemoryUsage heap = ManagementFactory.getMemoryMXBean().getHeapMemoryUsage();
	long heapMax = heap.getMax() > 0 ? heap.getMax() : heap.getCommitted();

	MBeanServer mbs = jeusServer();
	long busy = 0, max = 0;
	ArrayList listeners = new ArrayList();   // "<listener> <port> <active>/<max>"
	ArrayList pools = new ArrayList();       // "<name>:<active>/<max>"
	ArrayList working = new ArrayList();     // display=THREAD lines
	String note = null;

	if ( mbs == null ) {
		note = "JEUS MBean server not found";
	} else {
		// JEUS checks the caller of the MBeans, so log in with the given account for this request
		boolean loggedIn = false;
		if ( consoleId != null && consoleId.length() > 0 && consolePw != null ) {
			try {
				jeus.security.spi.LoginService.login(jeus.security.base.Subject.makeSubject(consoleId, consolePw));
				loggedIn = true;
			} catch ( Throwable t ) {
				note = "login failed for " + consoleId;
			}
		} else {
			note = "no console_id: JDBC pools and threads are not read";
		}

		if ( loggedIn ) {
			try {
				// web listeners and their thread pools:
				// JEUS:jeusType=WebListener,name=http1 (Port) and JEUS:jeusType=ThreadPool_WEBC,WebListener=http1,name=...
				String portListener = null;
				Map listenerPort = new TreeMap();
				Iterator it = mbs.queryNames(new ObjectName("JEUS:jeusType=WebListener,*"), null).iterator();
				while ( it.hasNext() ) {
					ObjectName on = (ObjectName) it.next();
					String name = on.getKeyProperty("name");
					String p = String.valueOf(attr(mbs, on, "Port"));
					listenerPort.put(name, p);
					if ( port != null && port.equals(p) )
						portListener = name;
				}

				Set threadPools = mbs.queryNames(new ObjectName("JEUS:jeusType=ThreadPool_WEBC,*"), null);
				Map listenerActive = new TreeMap();
				Map listenerMax = new TreeMap();
				it = threadPools.iterator();
				while ( it.hasNext() ) {
					ObjectName on = (ObjectName) it.next();
					String listener = on.getKeyProperty("WebListener");
					long m = num(attr(mbs, on, "max"));
					Vector states = (Vector) attr(mbs, on, "ThreadState_ALL_INFO");
					if ( m < 0 || states == null )
						continue;
					long a = 0;
					for ( int i = 0; i < states.size(); i++ ) {
						jeus.servlet.common.ThreadStateInfo s = (jeus.servlet.common.ThreadStateInfo) states.get(i);
						if ( !s.active )
							continue;
						a++;
						if ( "THREAD".equals(disp) && (portListener == null || portListener.equals(listener))
								&& (s.runningApp == null || !s.runningApp.equals(request.getRequestURI())) )
							working.add("Name=" + s.threadId + " Request=" + (s.runningApp == null ? "" : s.runningApp)
									+ " Time=" + s.elapsedTime + "ms");
					}
					listenerActive.put(listener, new Long(num(listenerActive.get(listener)) < 0 ? a : num(listenerActive.get(listener)) + a));
					listenerMax.put(listener, new Long(num(listenerMax.get(listener)) < 0 ? m : num(listenerMax.get(listener)) + m));
				}
				it = listenerMax.keySet().iterator();
				while ( it.hasNext() ) {
					String listener = (String) it.next();
					long a = num(listenerActive.get(listener));
					long m = num(listenerMax.get(listener));
					listeners.add(listener + " " + listenerPort.get(listener) + " " + a + "/" + m);
					if ( portListener == null || portListener.equals(listener) ) {
						busy += a;
						max += m;
					}
				}

				// JDBC connection pools of this container: JEUS:j2eeType=JDBCResource
				if ( poolCheck ) {
					it = mbs.queryNames(new ObjectName("JEUS:j2eeType=JDBCResource,*"), null).iterator();
					while ( it.hasNext() ) {
						Object[] cp = (Object[]) attr(mbs, (ObjectName) it.next(), "CPInfo");
						for ( int i = 0; cp != null && i < cp.length; i++ ) {
							Object c = cp[i];
							long active = call(c, "getActive");
							if ( active < 0 )
								active = call(c, "getSize") - call(c, "getIdle");
							pools.add(String.valueOf(c.getClass().getMethod("getName", new Class[0]).invoke(c, new Object[0]))
									.replace(":", "&#58;").replace(" ", "_") + ":" + active + "/" + call(c, "getMax"));
						}
					}
					Collections.sort(pools);
				}
			} catch ( Exception e ) {
				note = "MBeans not readable: " + e;
			} finally {
				try {
					jeus.security.spi.LoginService.logout();
				} catch ( Throwable t ) {
				}
			}
		}
	}

	// without the account the worker threads cannot be read: count the JVM threads as before
	if ( max == 0 ) {
		ThreadMXBean tm = ManagementFactory.getThreadMXBean();
		ThreadInfo[] ti = tm.getThreadInfo(tm.getAllThreadIds());
		for ( int i = 0; i < ti.length; i++ ) {
			if ( ti[i] == null )
				continue;
			max++;
			if ( ti[i].getThreadState() == Thread.State.RUNNABLE )
				busy++;
		}
	}

	StringBuffer sb = new StringBuffer();
	sb.append(" memory:");
	sb.append((heapMax - heap.getUsed()) / 1024 / 1024);
	sb.append("/");
	sb.append(heapMax / 1024 / 1024);
	sb.append("  thread:");
	sb.append(busy);
	sb.append("/");
	sb.append(max);
	if ( pools.size() > 0 ) {
		sb.append(" pool:");
		for ( int i = 0; i < pools.size(); i++ ) {
			if ( i > 0 )
				sb.append(" ");
			sb.append(pools.get(i));
		}
	}
	if ( note != null )
		System.out.println("moana wasCheck.jsp: " + note);
%>
<html>
<head>
<title>for JEUS 5, 6 Server (Last Update: 2026/12/03, Version 1.31)</title>
</head>
<body>
<%
	if ( "simple".equals(disp) ) {
		out.println(sb.toString());
	} else if ( "THREAD".equals(disp) ) {
		// one line per request in progress; the agent keeps lines that have Name, Request= and Time=
		for ( int i = 0; i < working.size(); i++ )
			out.println(((String) working.get(i)).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"));
	} else {
%>
<h3><%= application.getServerInfo() %></h3>
<pre><%= sb.toString() %></pre>
<% if ( note != null ) { %><p><%= note.replace("&", "&amp;").replace("<", "&lt;") %></p><% } %>
<table border="1" cellpadding="4">
<tr><th>Web listener</th><th>Port</th><th>Active/Max threads</th></tr>
<% for ( int i = 0; i < listeners.size(); i++ ) { String[] c = ((String) listeners.get(i)).split(" "); %>
<tr><td><%= c[0] %></td><td><%= c[1] %></td><td><%= c[2] %></td></tr>
<% } %>
</table>
<% } %>
</body>
</html>
