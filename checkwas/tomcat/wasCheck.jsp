<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" session="false"%>
<%@ page import="java.lang.management.*" %>
<%@ page import="javax.management.*" %>
<%@ page import="java.util.*" %>
<%--
  moana probe for Apache Tomcat 7 or later (written for 1.1.0, checked on Tomcat 7.0, 8.5 and 9.0). Deploy as
  <webapps>/checkwas/wasCheck.jsp. It reads the JDBC pool MBeans of DBCP (Tomcat 7), DBCP2 (Tomcat 8+) and
  tomcat-jdbc.

  display=simple (what the agent requests) prints one line:
     memory:<free MB>/<max MB>  thread:<busy>/<max> pool:<name>:<active>/<max> <name>:<active>/<max>
  memory  JVM heap
  thread  request threads of the connector whose port is listen_port (every connector when there is no match)
  pool    JDBC resources (DataSource MBeans) of the server; omitted with poolcheck=NO or when there is none.
          A name that several applications have (a resource of conf/context.xml) is shown as name@application

  display=THREAD (requested by the agent when the busy thread count reaches was_thread_info_limit) prints
  one line per request in progress:
     Name=<thread> Request=<method> <uri> Time=<elapsed>ms Client=<address>

  Otherwise the same figures are shown as a small page.
  Restrict access to the monitoring and dashboard servers: put their addresses in the context parameter
  moana.allow of WEB-INF/web.xml, for example
     <context-param><param-name>moana.allow</param-name><param-value>192.0.2.5,192.0.2.6</param-value></context-param>
  (or use a RemoteAddrValve in META-INF/context.xml).
--%>
<%!
	static long num(MBeanServer mbs, ObjectName on, String[] attributes) {
		for ( int i = 0; i < attributes.length; i++ ) {
			try {
				Object v = mbs.getAttribute(on, attributes[i]);
				if ( v != null )
					return Long.parseLong(v.toString());
			} catch ( Exception e ) {
			}
		}
		return -1;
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
	boolean poolCheck = !"NO".equals(request.getParameter("poolcheck"));

	MBeanServer mbs = ManagementFactory.getPlatformMBeanServer();
	MemoryUsage heap = ManagementFactory.getMemoryMXBean().getHeapMemoryUsage();
	long heapMax = heap.getMax() > 0 ? heap.getMax() : heap.getCommitted();

	// connector thread pools: Catalina:type=ThreadPool,name="http-nio-8080"
	long busy = 0, max = 0, portBusy = -1, portMax = -1;
	List<String> connectors = new ArrayList<String>();
	for ( Object o : new TreeSet<ObjectName>(mbs.queryNames(new ObjectName("*:type=ThreadPool,*"), null)) ) {
		ObjectName on = (ObjectName) o;
		if ( on.getKeyProperty("subType") != null )
			continue;
		long b = num(mbs, on, new String[] { "currentThreadsBusy" });
		long m = num(mbs, on, new String[] { "maxThreads" });
		if ( b < 0 || m < 0 )
			continue;
		String name = on.getKeyProperty("name").replace("\"", "");
		connectors.add(name + " " + b + "/" + m);
		busy += b;
		max += m;
		if ( port != null && port.length() > 0 && name.endsWith("-" + port) ) {
			portBusy = b;
			portMax = m;
		}
	}
	if ( portBusy >= 0 ) {
		busy = portBusy;
		max = portMax;
	}

	// JDBC resources: Catalina:type=DataSource,class=javax.sql.DataSource,name="jdbc/appDS"
	// A resource of conf/context.xml gives every web application its own pool under the same name; such
	// names get the application added: jdbc/appDS@shop (jdbc/appDS@ROOT for the root application).
	List<String> pools = new ArrayList<String>();
	if ( poolCheck ) {
		List<String[]> found = new ArrayList<String[]>();
		Map<String, Integer> count = new HashMap<String, Integer>();
		for ( Object o : new TreeSet<ObjectName>(mbs.queryNames(new ObjectName("*:type=DataSource,*"), null)) ) {
			ObjectName on = (ObjectName) o;
			if ( on.getKeyProperty("connectionpool") != null || on.getKeyProperty("name") == null )
				continue;
			long active = num(mbs, on, new String[] { "numActive", "active" });
			long total = num(mbs, on, new String[] { "maxTotal", "maxActive" });
			if ( active < 0 || total < 0 )
				continue;
			String name = on.getKeyProperty("name").replace("\"", "").replace(":", "&#58;").replace(" ", "_");
			String ctx = on.getKeyProperty("context");
			found.add(new String[] { name, ctx, active + "/" + total });
			count.put(name, count.containsKey(name) ? count.get(name) + 1 : 1);
		}
		for ( String[] f : found ) {
			String label = f[0];
			if ( count.get(f[0]) > 1 && f[1] != null )
				label += "@" + (f[1].length() <= 1 ? "ROOT" : f[1].substring(1).replace("/", "_").replace(" ", "_"));
			pools.add(label + ":" + f[2]);
		}
	}

	// requests being processed now: Catalina:type=RequestProcessor,worker="http-nio-8080",name=HttpRequest1
	// stage 3 is "service". The probe's own request is left out. Query strings are not shown.
	List<String> working = new ArrayList<String>();
	if ( "THREAD".equals(disp) ) {
		for ( Object o : new TreeSet<ObjectName>(mbs.queryNames(new ObjectName("*:type=RequestProcessor,*"), null)) ) {
			ObjectName on = (ObjectName) o;
			try {
				if ( num(mbs, on, new String[] { "stage" }) != 3 )
					continue;
				Object uri = mbs.getAttribute(on, "currentUri");
				if ( uri == null || uri.toString().equals(request.getRequestURI()) )
					continue;
				String worker = on.getKeyProperty("worker") == null ? "" : on.getKeyProperty("worker").replace("\"", "");
				if ( port != null && port.length() > 0 && portBusy >= 0 && !worker.endsWith("-" + port) )
					continue;
				Object thread = mbs.getAttribute(on, "workerThreadName");
				Object method = mbs.getAttribute(on, "method");
				Object remote = mbs.getAttribute(on, "remoteAddr");
				working.add("Name=" + (thread == null ? worker : thread) + " Request=" + (method == null ? "" : method + " ") + uri
						+ " Time=" + num(mbs, on, new String[] { "requestProcessingTime" }) + "ms Client=" + (remote == null ? "" : remote));
			} catch ( Exception e ) {
			}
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
%>
<html>
<head>
<title>for Tomcat 7+ Server JVM (Last Update: 2026/12/03, Version 1.32)</title>
</head>
<body>
<%
	if ( "simple".equals(disp) ) {
		out.println(sb.toString());
	} else if ( "THREAD".equals(disp) ) {
		// one line per request in progress; the agent keeps lines that have Name, Request= and Time=
		for ( int i = 0; i < working.size(); i++ )
			out.println(working.get(i).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"));
	} else {
%>
<h3><%= application.getServerInfo() %></h3>
<pre><%= sb.toString() %></pre>
<table border="1" cellpadding="4">
<tr><th>Connector</th><th>Busy/Max threads</th></tr>
<% for ( int i = 0; i < connectors.size(); i++ ) { String c = connectors.get(i); %>
<tr><td><%= c.substring(0, c.lastIndexOf(' ')) %></td><td><%= c.substring(c.lastIndexOf(' ') + 1) %></td></tr>
<% } %>
</table>
<% } %>
</body>
</html>
