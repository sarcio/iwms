<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" session="false"%>
<%@ page import="java.lang.management.*" %>
<%@ page import="java.lang.reflect.*" %>
<%@ page import="javax.management.*" %>
<%@ page import="java.util.*" %>
<%--
  moana probe for JBoss AS 4.2 to 7.1 and JBoss EAP 4.3 to 6.x (checked on AS 4.2.2, 5.1.0, 6.1.0, 7.1.0 and
  EAP 4.3.0 CP09, 6.1.0, 6.2.0). Deploy as <context>/checkwas/wasCheck.jsp. It reads the connectors and the
  connection pools of its own server, so no account is needed.

  display=simple (what the agent requests) prints one line:
     memory:<free MB>/<max MB>  thread:<busy>/<max> pool:<name>:<in use>/<max> ...
  memory  JVM heap
  thread  busy and maximum threads of the connector whose port is listen_port. When no connector has that
          port (an address translated by NAT, or Apache in front), the AJP connector is used, or the HTTP one
          with tpqueue=HTTP (jbs_thread_type = HTTP in targets.conf).
  pool    JDBC data sources: connections in use and the maximum pool size. The name is the JNDI name without
          "java:" and "jboss/datasources/". The bundled sample data sources DefaultDS and ExampleDS are left out.
          Omitted with poolcheck=NO.

  display=THREAD (requested by the agent when the busy thread count reaches was_thread_info_limit) prints
  one line per request in progress on that connector:
     Name=<thread> Request=<uri> Time=<elapsed>ms

  JBoss AS 4 to 6 and EAP 4 and 5 publish these figures as MBeans. JBoss AS 7 and EAP 6 do not, so the probe
  reads the JBoss Web connector and the IronJacamar pool objects of the server. When they cannot be read,
  the line has the heap and the number of threads of the JVM, as the probe before 1.40 did, and the reason
  goes to the server log.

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

	static Object attr(MBeanServer mbs, ObjectName on, String name) {
		try {
			return mbs.getAttribute(on, name);
		} catch ( Exception e ) {
			return null;
		}
	}

	static Object field(Object o, String name) throws Exception {
		for ( Class c = o.getClass(); c != null; c = c.getSuperclass() ) {
			try {
				Field f = c.getDeclaredField(name);
				f.setAccessible(true);
				return f.get(o);
			} catch ( NoSuchFieldException e ) {
			}
		}
		throw new NoSuchFieldException(o.getClass().getName() + "." + name);
	}

	static Object call(Object o, String name) throws Exception {
		for ( Class c = o.getClass(); c != null; c = c.getSuperclass() ) {
			try {
				Method m = c.getDeclaredMethod(name, new Class[0]);
				m.setAccessible(true);
				return m.invoke(o, new Object[0]);
			} catch ( NoSuchMethodException e ) {
			}
		}
		throw new NoSuchMethodException(o.getClass().getName() + "." + name);
	}

	static String root(Throwable t) {
		while ( t.getCause() != null && t.getCause() != t )
			t = t.getCause();
		return t.toString();
	}

	static String poolName(String jndi) {
		String n = jndi;
		if ( n.startsWith("java:") )
			n = n.substring(5);
		while ( n.startsWith("/") )
			n = n.substring(1);
		if ( n.startsWith("jboss/datasources/") )
			n = n.substring(18);
		return n.replace(":", "&#58;").replace(" ", "_");
	}

	static boolean sample(String name) {
		return "DefaultDS".equals(name) || "ExampleDS".equals(name);
	}

	/** One connector: name, port, busy and maximum threads, requests in progress. */
	static class Connector {
		String name;
		long port = -1, busy = -1, max = -1;
		ArrayList working = new ArrayList();
	}

	/** Picks the connector of listen_port, otherwise AJP (or HTTP with tpqueue=HTTP), otherwise the first one. */
	static Connector pick(ArrayList list, String port, boolean http) {
		for ( int i = 0; i < list.size(); i++ ) {
			Connector c = (Connector) list.get(i);
			if ( port != null && port.equals(String.valueOf(c.port)) )
				return c;
		}
		for ( int i = 0; i < list.size(); i++ ) {
			Connector c = (Connector) list.get(i);
			if ( c.name.toLowerCase().startsWith(http ? "http" : "ajp") )
				return c;
		}
		return list.isEmpty() ? null : (Connector) list.get(0);
	}

	/** JBoss AS 4 to 6, EAP 4 and 5: jboss.web and jboss.jca MBeans. */
	static void readMBeans(MBeanServer mbs, ArrayList connectors, ArrayList pools, boolean poolCheck, String self) throws Exception {
		Iterator it = mbs.queryNames(new ObjectName("jboss.web:type=ThreadPool,*"), null).iterator();
		while ( it.hasNext() ) {
			ObjectName on = (ObjectName) it.next();
			Connector c = new Connector();
			c.name = on.getKeyProperty("name");
			if ( c.name.startsWith("\"") )
				c.name = c.name.substring(1, c.name.length() - 1);
			c.port = num(attr(mbs, on, "port"));
			c.busy = num(attr(mbs, on, "currentThreadsBusy"));
			c.max = num(attr(mbs, on, "maxThreads"));
			Iterator rp = mbs.queryNames(new ObjectName("jboss.web:type=RequestProcessor,*"), null).iterator();
			while ( rp.hasNext() ) {
				ObjectName r = (ObjectName) rp.next();
				String worker = r.getKeyProperty("worker");
				if ( worker == null || !worker.replace("\"", "").equals(c.name) || num(attr(mbs, r, "stage")) != 3 )
					continue;
				String uri = String.valueOf(attr(mbs, r, "currentUri"));
				if ( !uri.equals(self) )
					c.working.add("Name=" + attr(mbs, r, "workerThreadName") + " Request=" + uri + " Time="
							+ attr(mbs, r, "requestProcessingTime") + "ms");
			}
			connectors.add(c);
		}

		if ( !poolCheck )
			return;
		it = mbs.queryNames(new ObjectName("jboss.jca:service=ManagedConnectionPool,*"), null).iterator();
		while ( it.hasNext() ) {
			ObjectName on = (ObjectName) it.next();
			String name = on.getKeyProperty("name");
			ObjectName mcf = new ObjectName("jboss.jca:service=ManagedConnectionFactory,name=" + name);
			if ( sample(name) || !"javax.sql.DataSource".equals(String.valueOf(attr(mbs, mcf, "ConnectionDefinition"))) )
				continue;
			long used = num(attr(mbs, on, "InUseConnectionCount"));
			long max = num(attr(mbs, on, "MaxSize"));
			if ( used >= 0 && max >= 0 )
				pools.add(poolName(name) + ":" + used + "/" + max);
		}
	}

	/**
	 * JBoss AS 7 and EAP 6: the JBoss Web connectors and the IronJacamar pools, found in the service container
	 * of the server (the JMX model of these versions is slow to query). Returns false on other versions.
	 */
	static boolean readServer(ArrayList connectors, ArrayList pools, boolean poolCheck, String self) throws Exception {
		// the server modules are visible from the class loader of the JMX subsystem
		ClassLoader cl = ManagementFactory.getPlatformMBeanServer().getClass().getClassLoader();
		Class current;
		try {
			current = Class.forName("org.jboss.as.server.CurrentServiceContainer", true, cl);
		} catch ( ClassNotFoundException e ) {
			return false;
		}
		Class registry = Class.forName("org.jboss.msc.service.ServiceRegistry", true, cl);
		Class controller = Class.forName("org.jboss.msc.service.ServiceController", true, cl);
		Class serviceName = Class.forName("org.jboss.msc.service.ServiceName", true, cl);
		Object container = current.getMethod("getServiceContainer", new Class[0]).invoke(null, new Object[0]);
		List names = (List) registry.getMethod("getServiceNames", new Class[0]).invoke(container, new Object[0]);
		Method getService = registry.getMethod("getService", new Class[] { serviceName });
		Method getValue = controller.getMethod("getValue", new Class[0]);

		Set jndiNames = new TreeSet();
		for ( int n = 0; n < names.size(); n++ ) {
			String name = (String) serviceName.getMethod("getCanonicalName", new Class[0]).invoke(names.get(n), new Object[0]);
			// jboss.data-source.<JNDI name>; AS 7.1.0 leaves out "java:" for data sources deployed as -ds.xml
			if ( name.startsWith("jboss.data-source.") && !name.startsWith("jboss.data-source.reference-factory.") ) {
				String jndi = name.substring(18);
				jndiNames.add(jndi.startsWith("java:") ? jndi : "java:" + jndi);
				continue;
			}
			if ( !name.startsWith("jboss.web.connector.") || name.indexOf('.', 20) >= 0 )
				continue;
			Object sc = getService.invoke(container, new Object[] { names.get(n) });
			if ( sc == null )
				continue;
			Object handler = call(getValue.invoke(sc, new Object[0]), "getProtocolHandler");
			Object endpoint = field(handler, "endpoint");
			Connector c = new Connector();
			c.name = name.substring(20);
			c.port = num(call(endpoint, "getPort"));
			c.busy = num(call(endpoint, "getCurrentThreadsBusy"));
			c.max = num(call(endpoint, "getMaxThreads"));
			try {
				List requests = (List) field(field(field(handler, "cHandler"), "global"), "processors");
				for ( int i = 0; i < requests.size(); i++ ) {
					Object r = requests.get(i);
					if ( num(call(r, "getStage")) != 3 )
						continue;
					String uri = String.valueOf(call(r, "getCurrentUri"));
					if ( !uri.equals(self) )
						c.working.add("Name=" + call(r, "getWorkerThreadName") + " Request=" + uri + " Time="
								+ call(r, "getRequestProcessingTime") + "ms");
				}
			} catch ( Exception e ) {
				// requests in progress are optional
			}
			connectors.add(c);
		}

		if ( !poolCheck )
			return true;
		javax.naming.InitialContext ctx = new javax.naming.InitialContext();
		Iterator it = jndiNames.iterator();
		while ( it.hasNext() ) {
			String jndi = (String) it.next();
			String name = poolName(jndi);
			if ( sample(name) )
				continue;
			try {
				Object pool = call(field(ctx.lookup(jndi), "cm"), "getPool");
				long max = num(call(field(pool, "poolConfiguration"), "getMaxSize"));
				long free = num(call(call(pool, "getStatistics"), "getAvailableCount"));
				if ( max >= 0 && free >= 0 )
					pools.add(name + ":" + (max - free) + "/" + max);
			} catch ( Exception e ) {
				// disabled or not bound
			}
		}
		return true;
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
	boolean http = "HTTP".equalsIgnoreCase(request.getParameter("tpqueue"));
	boolean poolCheck = !"NO".equals(request.getParameter("poolcheck"));

	MemoryUsage heap = ManagementFactory.getMemoryMXBean().getHeapMemoryUsage();
	long heapMax = heap.getMax() > 0 ? heap.getMax() : heap.getCommitted();

	ArrayList connectors = new ArrayList();
	ArrayList pools = new ArrayList();
	String note = null;
	try {
		if ( !readServer(connectors, pools, poolCheck, request.getRequestURI()) ) {
			MBeanServer web = null;
			ArrayList servers = MBeanServerFactory.findMBeanServer(null);
			for ( int i = 0; i < servers.size() && web == null; i++ ) {
				MBeanServer s = (MBeanServer) servers.get(i);
				if ( s.queryNames(new ObjectName("jboss.web:type=ThreadPool,*"), null).size() > 0 )
					web = s;
			}
			if ( web != null )
				readMBeans(web, connectors, pools, poolCheck, request.getRequestURI());
			else
				note = "no JBoss Web connector found";
		}
	} catch ( Throwable t ) {
		note = "connectors and pools not read: " + root(t);
		connectors.clear();
		pools.clear();
	}
	Collections.sort(pools);

	Connector c = pick(connectors, port, http);
	long busy, max;
	if ( c != null && c.busy >= 0 && c.max > 0 ) {
		busy = c.busy;
		max = c.max;
	} else {
		// fallback: the threads of the JVM, RUNNABLE ones counted as busy
		busy = 0;
		max = 0;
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
<title>for JBoss AS 4.2 to 7.1, EAP 4.3 to 6 Server (Last Update: 2026/12/03, Version 1.41)</title>
</head>
<body>
<%
	if ( "simple".equals(disp) ) {
		out.println(sb.toString());
	} else if ( "THREAD".equals(disp) ) {
		// one line per request in progress; the agent keeps lines that have Name, Request= and Time=
		for ( int i = 0; c != null && i < c.working.size(); i++ )
			out.println(((String) c.working.get(i)).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"));
	} else {
%>
<h3><%= application.getServerInfo() %></h3>
<pre><%= sb.toString() %></pre>
<% if ( note != null ) { %><p><%= note.replace("&", "&amp;").replace("<", "&lt;") %></p><% } %>
<table border="1" cellpadding="4">
<tr><th>Connector</th><th>Port</th><th>Busy/Max threads</th></tr>
<% for ( int i = 0; i < connectors.size(); i++ ) { Connector k = (Connector) connectors.get(i); %>
<tr><td><%= k.name %></td><td><%= k.port %></td><td><%= k.busy %>/<%= k.max %></td></tr>
<% } %>
</table>
<% } %>
</body>
</html>
