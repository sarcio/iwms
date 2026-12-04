<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" session="false"%>
<%@ page import="java.lang.management.*" %>
<%@ page import="javax.management.*" %>
<%@ page import="java.util.*" %>
<%@ page import="java.security.PrivilegedExceptionAction" %>
<%--
  moana probe for WebSphere Application Server 8.5 and 9.0 (traditional; checked on 8.5.5.31 and 9.0.5.29).
  Deploy as <context>/checkwas/wasCheck.jsp. It reads the MBeans and PMI statistics of its own server.

  display=simple (what the agent requests) prints one line:
     memory:<free MB>/<max MB>  thread:<active>/<max> pool:<JNDI name>:<in use>/<max> ...
  memory  JVM heap
  thread  active threads of the WebContainer thread pool and its maximum size
  pool    data sources of the server: connections in use (pool size minus free pool size) and maxConnections.
          WebSphere makes a pool at the first lookup of its data source, so one not used yet is not shown.
          Omitted with poolcheck=NO.
  With administrative security on, threads and pools need console_id and console_pw (a user with the
  monitor role or higher). Without them, or when the login fails, the line has the heap and the number of
  WebContainer threads of the JVM, as the probe before 1.30 did, and the reason goes to SystemOut.log.
  PMI must be enabled (the default "basic" statistic set is enough).
  display=THREAD is not supported: WebSphere does not show the request each thread is working on.

  Restrict access to the monitoring and dashboard servers: put their addresses in the context parameter
  moana.allow of WEB-INF/web.xml, for example
     <context-param><param-name>moana.allow</param-name><param-value>192.0.2.5,192.0.2.6</param-value></context-param>
--%>
<%!
	static long num(Object v) {
		try {
			return v == null ? -1 : Long.parseLong(v.toString());
		} catch ( Exception e ) {
			return -1;
		}
	}

	static long current(com.ibm.websphere.pmi.stat.WSStats stats, String name) {
		Object s = stats == null ? null : stats.getStatistic(name);
		return s instanceof com.ibm.websphere.pmi.stat.WSRangeStatistic ? ((com.ibm.websphere.pmi.stat.WSRangeStatistic) s).getCurrent() : -1;
	}

	static String root(Throwable t) {
		while ( t.getCause() != null )
			t = t.getCause();
		return t.toString();
	}

	/** Reads the WebContainer thread pool and the data sources. */
	static class Reader implements PrivilegedExceptionAction {
		MBeanServer mbs;
		boolean poolCheck;
		long busy = -1, max = -1;
		ArrayList pools = new ArrayList();

		public Object run() throws Exception {
			ObjectName perf = (ObjectName) mbs.queryNames(new ObjectName("WebSphere:type=Perf,*"), null).iterator().next();
			String[] sig = new String[] { ObjectName.class.getName(), Boolean.class.getName() };

			Iterator it = mbs.queryNames(new ObjectName("WebSphere:type=ThreadPool,name=WebContainer,*"), null).iterator();
			if ( it.hasNext() ) {
				ObjectName on = (ObjectName) it.next();
				max = num(mbs.getAttribute(on, "maximumSize"));
				com.ibm.websphere.pmi.stat.WSStats st = (com.ibm.websphere.pmi.stat.WSStats) mbs.invoke(perf, "getStatsObject",
						new Object[] { on, Boolean.FALSE }, sig);
				busy = current(st, "ActiveCount");
			}

			if ( poolCheck ) {
				// maxConnections of each data source by JNDI name; PMI keeps the pools under their JDBC provider
				Map maxByJndi = new TreeMap();
				it = mbs.queryNames(new ObjectName("WebSphere:type=DataSource,*"), null).iterator();
				while ( it.hasNext() ) {
					ObjectName on = (ObjectName) it.next();
					try {
						Object jndi = mbs.getAttribute(on, "jndiName");
						long m = num(mbs.getAttribute(on, "maxConnections"));
						if ( jndi != null && m >= 0 )
							maxByJndi.put(jndi.toString(), new Long(m));
					} catch ( Exception e ) {
						// the pool is made at the first lookup of the data source; not used yet
					}
				}
				Map inUse = new HashMap();
				it = mbs.queryNames(new ObjectName("WebSphere:type=JDBCProvider,*"), null).iterator();
				while ( it.hasNext() ) {
					com.ibm.websphere.pmi.stat.WSStats st = (com.ibm.websphere.pmi.stat.WSStats) mbs.invoke(perf, "getStatsObject",
							new Object[] { it.next(), Boolean.TRUE }, sig);
					com.ibm.websphere.pmi.stat.WSStats[] subs = st == null ? null : st.getSubStats();
					for ( int i = 0; subs != null && i < subs.length; i++ ) {
						long size = current(subs[i], "PoolSize");
						long free = current(subs[i], "FreePoolSize");
						if ( size >= 0 && free >= 0 )
							inUse.put(subs[i].getName(), new Long(size - free));
					}
				}
				it = maxByJndi.keySet().iterator();
				while ( it.hasNext() ) {
					String jndi = (String) it.next();
					long used = inUse.get(jndi) == null ? 0 : ((Long) inUse.get(jndi)).longValue();
					pools.add(jndi.replace(":", "&#58;").replace(" ", "_") + ":" + used + "/" + maxByJndi.get(jndi));
				}
			}
			return null;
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
	String consoleId = request.getParameter("console_id");
	String consolePw = request.getParameter("console_pw");

	MemoryUsage heap = ManagementFactory.getMemoryMXBean().getHeapMemoryUsage();
	long heapMax = heap.getMax() > 0 ? heap.getMax() : heap.getCommitted();

	Reader reader = new Reader();
	reader.poolCheck = !"NO".equals(request.getParameter("poolcheck"));
	String note = null;
	try {
		reader.mbs = com.ibm.websphere.management.AdminServiceFactory.getMBeanFactory().getMBeanServer();
		if ( consoleId != null && consoleId.length() > 0 && consolePw != null ) {
			javax.security.auth.login.LoginContext lc = new javax.security.auth.login.LoginContext("WSLogin",
					new com.ibm.websphere.security.auth.callback.WSCallbackHandlerImpl(consoleId, consolePw));
			lc.login();
			com.ibm.websphere.security.auth.WSSubject.doAs(lc.getSubject(), reader);
		} else {
			reader.run();   // administrative security off
		}
	} catch ( Throwable t ) {
		note = "threads and pools not read: " + root(t);
		reader.busy = -1;
		reader.pools.clear();
	}

	// fallback: the WebContainer threads of the JVM, RUNNABLE ones counted as active
	long busy = reader.busy, max = reader.max;
	if ( busy < 0 || max < 0 ) {
		busy = 0;
		max = 0;
		ThreadMXBean tm = ManagementFactory.getThreadMXBean();
		ThreadInfo[] ti = tm.getThreadInfo(tm.getAllThreadIds());
		for ( int i = 0; i < ti.length; i++ ) {
			if ( ti[i] == null || ti[i].getThreadName().indexOf("WebContainer") < 0 )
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
	if ( reader.pools.size() > 0 ) {
		sb.append(" pool:");
		for ( int i = 0; i < reader.pools.size(); i++ ) {
			if ( i > 0 )
				sb.append(" ");
			sb.append(reader.pools.get(i));
		}
	}
	if ( note != null )
		System.out.println("moana wasCheck.jsp: " + note);
%>
<html>
<head>
<title>for WebSphere 8.5, 9.0 Server (Last Update: 2026/12/03, Version 1.31)</title>
</head>
<body>
<%
	if ( "simple".equals(disp) ) {
		out.println(sb.toString());
	} else if ( !"THREAD".equals(disp) ) {
%>
<h3><%= application.getServerInfo() %></h3>
<pre><%= sb.toString() %></pre>
<% if ( note != null ) { %><p><%= note.replace("&", "&amp;").replace("<", "&lt;") %></p><% } %>
<% } %>
</body>
</html>
