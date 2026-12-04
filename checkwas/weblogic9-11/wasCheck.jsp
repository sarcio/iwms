<%@ page language="java" import="java.io.*" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.lang.*" %>
<%@ page import="java.lang.management.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="weblogic.management.*" %>
<%@ page import="weblogic.management.configuration.*" %>
<%@ page import="weblogic.management.runtime.ExecuteThread" %>
<%@ page import="weblogic.management.runtime.ServerRuntimeMBean" %>
<%@ page import="weblogic.management.runtime.JVMRuntimeMBean" %>
<%@ page import="weblogic.management.runtime.ThreadPoolRuntimeMBean" %>
<%@ page import="weblogic.management.runtime.ExecuteQueueRuntimeMBean" %>
<%@ page import="weblogic.management.runtime.JDBCServiceRuntimeMBean" %>
<%@ page import="weblogic.management.runtime.JDBCDataSourceRuntimeMBean" %>
<%@ page import="weblogic.management.runtime.JDBCConnectionPoolRuntimeMBean" %>
<%@ page import="weblogic.management.mbeanservers.runtime.RuntimeServiceMBean" %>
<%@ page import="javax.management.*" %>
<%@ page contentType="text/html; charset=EUC-KR" %>
<%!
	private String getCurrentRequestStartTime
	(
		long 	a,
		long 	b
	)
	{
		String r = " (";

		if ( a-b > 1000*60*60 ) r = r + (a-b)/(1000*60*60) + " hours)";
		else if ( a-b > 1000*60 ) r = r + (a-b)/(1000*60) + " mins)";
		else if ( a-b > 1000 ) r = r + (a-b)/(1000) + " secs)";
		else r = r + (a-b) + " msecs)";
		
		return r;
	}
%>
<%
	javax.naming.Context ctx = null;
	weblogic.management.MBeanHome home = null;
	WebLogicMBean[] pools = null;

	int cnt = 0;
        int poolRuntimeCnt = 0;
        int poolCnt = 0;
	String wasSts = "OK";
	String[] poolAct = {""};
	String[] poolRuntimeName = {""};
	String[] poolRuntime = {""};
	String[] poolSts = {"DOWN"};
	String[] poolName = {""};
	String[] poolURL = {""};
	String[] poolSid = {""};
	String[] poolDriver = {""};
        ArrayList jdbcRTName = new ArrayList();
        ArrayList jdbcRTURL = new ArrayList();
	String simple = "";
	StringBuffer sb = new StringBuffer();
	StringBuffer sbt = new StringBuffer();

	java.util.Date date = new java.util.Date();
	java.text.SimpleDateFormat dateFormat = new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
	String dateStr = dateFormat.format(date);
	String listen_ip = request.getParameter("listen_ip");
	String listen_port = request.getParameter("listen_port");
	String console_id = request.getParameter("console_id");
	String console_pw = request.getParameter("console_pw");

	String display = request.getParameter("display");
	String poolcheck = request.getParameter("poolcheck");
	String stcktrc = request.getParameter("stcktrc");

	JDBCConnectionPoolRuntimeMBean[] jdbcConnectionPoolRuntime = null;

	try
	{
		Hashtable props = new Hashtable();
		props.put(Context.INITIAL_CONTEXT_FACTORY, "weblogic.jndi.WLInitialContextFactory");
		props.put(Context.PROVIDER_URL, "t3://"+listen_ip+":"+listen_port);
		props.put(Context.SECURITY_PRINCIPAL, console_id);
		props.put(Context.SECURITY_CREDENTIALS, console_pw);
		ctx = new InitialContext(props);

		home = (MBeanHome)ctx.lookup(MBeanHome.LOCAL_JNDI_NAME);

// JVMRuntime
                Set jBeans = home.getMBeansByType("JVMRuntime");
		sb.append("\nJVMHeapInfo:\n----------------------------");

                JVMRuntimeMBean[] jvmRuntimeMBean = (JVMRuntimeMBean[])jBeans.toArray(new JVMRuntimeMBean[0]);
		simple += " memory:";

		if ( jvmRuntimeMBean.length > 0 )
		{
        		long heapTot = 0;
        		long heapFre = 0;

			if ( display != null && ( display.indexOf("memory") >= 0 || display.equals("ALL") || display.equals("simple") ) )
			{
				heapTot = (Long)(jvmRuntimeMBean[0].getHeapSizeCurrent())/(1024*1024);
				heapFre = (Long)(jvmRuntimeMBean[0].getHeapFreeCurrent())/(1024*1024);

				sb.append("\ngetName=");
				sb.append(jvmRuntimeMBean[0].getName());
				sb.append("\ngetHeapSizeCurrent=");
				sb.append(heapTot);
				sb.append("\ngetHeapFreeCurrent=");
				sb.append(heapFre);
			}
			simple += heapFre+"/"+heapTot+" ";
		}
		
// ExecuteQueueRuntime
		Set tBeans = home.getMBeansByType("ThreadPoolRuntime");
		Set eBeans = home.getMBeansByType("ExecuteQueueRuntime");

		//System.out.println("tBean.size="+tBeans.size());
		//System.out.println("eBean.size="+eBeans.size());

		if ( tBeans.size() > 0 ) 
		{
                        sb.append("\n\nThreadPoolInfo:\n----------------------------");
			ThreadPoolRuntimeMBean[] threadPoolRuntime = (ThreadPoolRuntimeMBean[])tBeans.toArray(new ThreadPoolRuntimeMBean[0]);
			simple += " thread:";
			int v_active_thread = 0;

			for ( int i=0; i<threadPoolRuntime.length; i++ )
			{
				ExecuteThread[] executeThreads = threadPoolRuntime[i].getExecuteThreads();	

				if ( display != null && ( display.indexOf("THREAD") >= 0 || display.equals("ALL") ) )
				{
					sb.append("\nExecuteQueueType=self-tuning");
                                	sb.append("\ngetName=");
                                	sb.append(threadPoolRuntime[i].getName());
                                	sb.append("\ngetExecuteThreadTotalCount=");
                                	sb.append(threadPoolRuntime[i].getExecuteThreadTotalCount());

					sb.append("\n\nThreadInfo:\n----------------------------");

                                	for ( int k=0; k<executeThreads.length; k++)
                                	{
						sb.append("\n\n["+k+"] getWorkManagerName=");
						if ( executeThreads[k].getWorkManagerName() != null ) sb.append(executeThreads[k].getWorkManagerName());

                                        	if ( !( executeThreads[k].getCurrentRequest() == null || executeThreads[k].getCurrentRequest().equals("null") ) )
                                        	{
							sb.append("\ngetCurrentRequest=");
                                                        sb.append("<b>"+executeThreads[k].getCurrentRequest()+"</b>");
                                                        if ( executeThreads[k].getApplicationName() != null ) sb.append("\ngetApplicationName="+executeThreads[k].getApplicationName());
                                                        if ( executeThreads[k].getModuleName() != null ) sb.append("\ngetModuleName="+executeThreads[k].getModuleName());
                                                        sb.append("\ngetCurrentRequestStartTime="+(System.currentTimeMillis()-executeThreads[k].getCurrentRequestStartTime()));
                                                        sb.append(getCurrentRequestStartTime(System.currentTimeMillis(),executeThreads[k].getCurrentRequestStartTime()));
                                                        if ( executeThreads[k].isStuck() ) sb.append("\nisStuck=<b>stuck</b> working");
	
                                                	sb.append("<b>"+executeThreads[k].getCurrentRequest()+"</b>");
                                                	if ( executeThreads[k].getApplicationName() != null ) sb.append("\ngetApplicationName="+executeThreads[k].getApplicationName());
                                                	if ( executeThreads[k].getModuleName() != null ) sb.append("\ngetModuleName="+executeThreads[k].getModuleName());
                                                	if ( executeThreads[k].getUser() != null ) sb.append("\ngetModuleName="+executeThreads[k].getUser());
                                                	sb.append("\ngetCurrentRequestStartTime="+(System.currentTimeMillis()-executeThreads[k].getCurrentRequestStartTime()));
                                                	if ( !( executeThreads[k].isIdle() ) ) v_active_thread++;
                                                	if ( executeThreads[k].isStuck() ) sb.append("\nisStuck=<b>stuck</b> working");

                                                	if ( display.equals("THREAD") )
                                                	{
                                                        	sbt.append("\nName=");
                                                        	sbt.append(executeThreads[k].getName());
                                                        	sbt.append(" Request=");
                                                        	sbt.append(executeThreads[k].getCurrentRequest());
                                                        	sbt.append(" Time=");
                                                        	sbt.append(System.currentTimeMillis()-executeThreads[k].getCurrentRequestStartTime());
                                                	}
                                        	}

					}
                                }
	                        else if ( display != null && display.equals("simple") )
                        	{
                                	for ( int k=0; k<executeThreads.length; k++)
                                	{
                                        	if ( !( executeThreads[k].getCurrentRequest() == null || executeThreads[k].getCurrentRequest().equals("null") ) )
                                        	{
                                                	if ( !( executeThreads[k].isIdle() ) ) v_active_thread++;
                                        	}
                                	}
                        	}
				simple += v_active_thread+"/"+threadPoolRuntime[i].getExecuteThreadTotalCount()+" ";
			}
		}
		else if ( eBeans.size() > 0 )
		{
                	sb.append("\n\nExecuteQueueInfo:\n----------------------------");

                        ExecuteQueueRuntimeMBean[] defaultExecuteQueueRuntime = (ExecuteQueueRuntimeMBean[])eBeans.toArray(new ExecuteQueueRuntimeMBean[0]);
			simple += " thread:";

			for ( int i=0; i<defaultExecuteQueueRuntime.length; i++ )
			{
				//System.out.println("defaultExecuteQueueRuntime["+i+"].getName="+defaultExecuteQueueRuntime[i].getName());
                        	if ( ( defaultExecuteQueueRuntime[i].getName()).equals("default") )
                        	{
					if ( display != null && ( display.indexOf("THREAD") >= 0 || display.equals("ALL") ) )
					{
						sb.append("\nExecuteQueueType=classic");
						sb.append("\ngetName=");
                                        	sb.append(defaultExecuteQueueRuntime[i].getName());
                                        	sb.append("\ngetExecuteThreadTotalCount=");
                                        	sb.append(defaultExecuteQueueRuntime[i].getExecuteThreadTotalCount());
                                        	sb.append("\ngetExecuteThreadIdleCount=");
                                        	sb.append(defaultExecuteQueueRuntime[i].getExecuteThreadCurrentIdleCount());

						ExecuteThread[] executeThreads = defaultExecuteQueueRuntime[i].getExecuteThreads();

						sb.append("\n\nThreadInfo:\n----------------------------");

						for ( int k=0; k<executeThreads.length; k++ )
						{
							sb.append("\n\n["+k+"] getWorkManagerName=");
							if ( executeThreads[k].getWorkManagerName() != null ) sb.append(executeThreads[k].getWorkManagerName());
								
							if ( !( executeThreads[k].getCurrentRequest() == null || executeThreads[k].getCurrentRequest().equals("null") ) )
							{
								sb.append("\ngetCurrentRequest=");
								sb.append("<b>"+executeThreads[k].getCurrentRequest()+"</b>");
								if ( executeThreads[k].getApplicationName() != null ) sb.append("\ngetApplicationName="+executeThreads[k].getApplicationName());
                                                        	if ( executeThreads[k].getModuleName() != null ) sb.append("\ngetModuleName="+executeThreads[k].getModuleName());
                                                        	sb.append("\ngetCurrentRequestStartTime="+(System.currentTimeMillis()-executeThreads[k].getCurrentRequestStartTime()));
								sb.append(getCurrentRequestStartTime(System.currentTimeMillis(),executeThreads[k].getCurrentRequestStartTime()));
                                                        	if ( executeThreads[k].isStuck() ) sb.append("\nisStuck=<b>stuck</b> working");

                                                        	if ( display.equals("THREAD") )
                                                        	{
                                                               	 	sbt.append("\nName=");
                                                               	 	sbt.append(executeThreads[k].getName());
                                                                	sbt.append(" Request=");
                                                                	sbt.append(executeThreads[k].getCurrentRequest());
                                                                	sbt.append(" Time=");
                                                                	sbt.append(System.currentTimeMillis()-executeThreads[k].getCurrentRequestStartTime());
                                                        	}
							}
						}
					}
					simple += (defaultExecuteQueueRuntime[i].getExecuteThreadTotalCount()-defaultExecuteQueueRuntime[i].getExecuteThreadCurrentIdleCount())+"/"+defaultExecuteQueueRuntime[i].getExecuteThreadTotalCount()+" ";
                                }
                        }
		}

		// 1.22: WebLogic 9 and later (self-tuning thread pool). The thread pool figures and the requests in progress
		// come from the runtime MBean server; the JVM thread states below are used only when that fails.
		boolean vThreadPoolDone = false;

		if ( tBeans.size() == 0 && eBeans.size() == 1 )
		{
			try
			{
				javax.management.MBeanServer vRuntime = (javax.management.MBeanServer)new InitialContext().lookup("java:comp/env/jmx/runtime");
				Iterator vPools = vRuntime.queryNames(new javax.management.ObjectName("com.bea:Type=ThreadPoolRuntime,*"), null).iterator();

				if ( vPools.hasNext() )
				{
					javax.management.ObjectName vPool = (javax.management.ObjectName)vPools.next();
					int vTotal = ((Number)vRuntime.getAttribute(vPool, "ExecuteThreadTotalCount")).intValue();
					int vIdle = ((Number)vRuntime.getAttribute(vPool, "ExecuteThreadIdleCount")).intValue();
					int vStandby = ((Number)vRuntime.getAttribute(vPool, "StandbyThreadCount")).intValue();

					sb.append("\n\nThreadPoolRuntime:\n----------------------------");
					sb.append("\ngetExecuteThreadTotalCount=" + vTotal);
					sb.append("\ngetExecuteThreadIdleCount=" + vIdle);
					sb.append("\ngetStandbyThreadCount=" + vStandby);

					if ( display != null && ( display.indexOf("THREAD") >= 0 || display.equals("ALL") ) )
					{
						ExecuteThread[] vThreads = (ExecuteThread[])vRuntime.getAttribute(vPool, "ExecuteThreads");

						for ( int k=0; vThreads != null && k<vThreads.length; k++ )
						{
							String vRequest = vThreads[k].getCurrentRequest();
							if ( vRequest == null || vRequest.equals("null") || vRequest.equals("") ) continue;
							vRequest = vRequest.replace('\n', ' ').replace('\r', ' ');
							// WebLogic 10 gives the whole request with its headers: keep the method and the path only
							if ( vRequest.indexOf("[ ") >= 0 && vRequest.indexOf(" HTTP/") > vRequest.indexOf("[ ") )
								vRequest = vRequest.substring(vRequest.indexOf("[ ")+2, vRequest.indexOf(" HTTP/"));
							if ( vRequest.indexOf('?') >= 0 ) vRequest = vRequest.substring(0, vRequest.indexOf('?'));
							// this request itself
							if ( vRequest.endsWith(request.getRequestURI()) ) continue;
							long vElapsed = System.currentTimeMillis()-vThreads[k].getCurrentRequestStartTime();

							sb.append("\n\n" + vThreads[k].getName() + "\ngetCurrentRequest=" + vRequest + "\ngetCurrentRequestStartTime=" + vElapsed);
							if ( display.equals("THREAD") )
							{
								sbt.append("\nName=");
								sbt.append(vThreads[k].getName());
								sbt.append(" Request=");
								sbt.append(vRequest);
								sbt.append(" Time=");
								sbt.append(vElapsed);
							}
						}
					}

					simple += (vTotal-vIdle-vStandby)+"/"+vTotal+" ";
					vThreadPoolDone = true;
				}
			}
			catch(Throwable t)
			{
				sb.append("\nThreadPoolRuntime not available: " + t);
			}
		}

		if ( !vThreadPoolDone && tBeans.size() == 0 && eBeans.size() == 1 )
		{
			ThreadMXBean vThreadMXBean = ManagementFactory.getThreadMXBean();
			sb.append("\n\nThreadMXInfo:\n----------------------------");

                	sb.append("\n[JVM Thread] CurrentThreadCount=");
                	sb.append(vThreadMXBean.getThreadCount());
                	sb.append("\n[JVM Thread] CurrentDaemonThreadCount=");
                	sb.append(vThreadMXBean.getDaemonThreadCount());
                	sb.append("\n[JVM Thread] PeakThreadCount=");
                	sb.append(vThreadMXBean.getPeakThreadCount());
                	sb.append("\n[JVM Thread] TotalStartedThreadCount=");
                	sb.append(vThreadMXBean.getTotalStartedThreadCount());
                	sb.append("\n");

                	long[] vAllThreadIds = vThreadMXBean.getAllThreadIds();
                	ThreadInfo[] vThreadInfo = vThreadMXBean.getThreadInfo(vAllThreadIds);

			int vThreadTotalCount = 0;
			int vThreadActiveCount = 0;

                	for ( int i=0; i<vThreadInfo.length; i++)
                	{
				if ( vThreadInfo[i].getThreadName() != null && vThreadInfo[i].getThreadName().indexOf("weblogic.kernel.Default") >= 0 )	
				{
					vThreadTotalCount++;

                        		sb.append("\nThread ID=");
                        		sb.append(vThreadInfo[i].getThreadId());
                        		sb.append("\nThreadName=");
                        		sb.append(vThreadInfo[i].getThreadName());
                        		sb.append("\nThreadState=");

                        		if ( vThreadInfo[i].getThreadState().toString().equals("RUNNABLE") ) 
					{
						vThreadActiveCount++;
						sb.append("<b>RUNNABLE</b>");
					}
                        		else sb.append(vThreadInfo[i].getThreadState());

                        		sb.append("\n");
				}
                	}

                        sb.append("\n[WLS Thread] TotalThreadCount=");
                        sb.append(vThreadTotalCount);
			sb.append("\n[WLS Thread] ActiveThreadCount=");
			sb.append(vThreadActiveCount);

			simple += vThreadActiveCount+"/"+vThreadTotalCount+" ";
		}

// JDBCConnectionPoolRuntime
		Set jrBeans = home.getMBeansByType("JDBCConnectionPoolRuntime");

                sb.append("\n\nJDBCInfo:\n----------------------------");

		jdbcConnectionPoolRuntime = (JDBCConnectionPoolRuntimeMBean[])jrBeans.toArray(new JDBCConnectionPoolRuntimeMBean[0]);

		if ( jdbcConnectionPoolRuntime.length > 0 )
		{
                        simple += " pool:";
                        for ( int i=0; i<jdbcConnectionPoolRuntime.length; i++ )
                        {
                                if ( display != null && ( display.indexOf("pool") >= 0 || display.equals("ALL") ) )
                                {
					//System.out.println("<moana> DataSource["+i+"] Name="+jdbcConnectionPoolRuntime[i].getName());
					sb.append("\n[");
					sb.append(i);
					sb.append("] getName=");
                                        sb.append(jdbcConnectionPoolRuntime[i].getName());
                                        sb.append(" (");

                                        if ( jdbcConnectionPoolRuntime[i].getState().indexOf("Unhealth") >= 0 ) sb.append("<b>"+jdbcConnectionPoolRuntime[i].getState()+"</b>");
                                        else sb.append(jdbcConnectionPoolRuntime[i].getState());

                                        sb.append(")\ngetVersionJDBCDriver=");
                                        sb.append(jdbcConnectionPoolRuntime[i].getVersionJDBCDriver());
                                        sb.append("\ngetMaxCapacity=");
                                        sb.append(jdbcConnectionPoolRuntime[i].getMaxCapacity());
                                        sb.append("\ngetActiveConnectionsCurrentCount=");
                                        sb.append(jdbcConnectionPoolRuntime[i].getActiveConnectionsCurrentCount());
                                        sb.append("\n");
                                }
                                simple += jdbcConnectionPoolRuntime[i].getName()+":"+jdbcConnectionPoolRuntime[i].getActiveConnectionsCurrentCount()+"/"+jdbcConnectionPoolRuntime[i].getMaxCapacity()+" ";
                        }
		}

// JDBCConnectionPoolConfig
		Set jcBeans = home.getMBeansByType("JDBCConnectionPoolConfig");
		JDBCConnectionPoolMBean[] jdbcConnectionPoolConfig = (JDBCConnectionPoolMBean[])jcBeans.toArray(new JDBCConnectionPoolMBean[0]);
		poolCnt = jdbcConnectionPoolConfig.length;

                System.out.println(dateStr+" " + request.getRemoteAddr() + " cBeans.size()="+poolCnt);

                if ( poolCnt > 0 )
                {
			poolDriver = new String[poolCnt];
                        poolRuntime = new String[poolCnt];
                        poolSts = new String[poolCnt];
                        poolName = new String[poolCnt];
                        poolURL = new String[poolCnt];
                        poolSid = new String[poolCnt];

                        for ( int i=0;i<poolCnt;i++ )
                        {
                                poolRuntime[i] = "NotRuntime";
                                poolSts[i] = "DOWN";
                                poolName[i] = jdbcConnectionPoolConfig[i].getName();
                                poolURL[i] = jdbcConnectionPoolConfig[i].getURL();
                                poolSid[i] = poolURL[i].substring(poolURL[i].lastIndexOf('@')+1);

                                for ( int j=0;j<jdbcConnectionPoolRuntime.length; j++ )
                                {
                                        if ( poolName[i].equals(jdbcConnectionPoolRuntime[j].getName()) )
                                        {
                                                poolRuntime[i] = "Runtime";
                                                poolDriver[i] = jdbcConnectionPoolRuntime[j].getVersionJDBCDriver();
						jdbcRTName.add(poolName[i]);
						jdbcRTURL.add(poolSid[i]);
                                                j = jdbcConnectionPoolRuntime.length;
                                        }
                                }
                        }
                }
	}
        catch(Exception e)
        {
                e.printStackTrace();
        }
        finally
        {
                try
                {
                        if ( ctx != null ) ctx.close();
                }
                catch(Exception e) { }
        }

        if ( poolCnt > 0 && ( poolcheck == null || !( poolcheck.equals("NO") || poolcheck.equals("no") ) ) )
        {
                java.sql.Connection conn = null;
                Statement stmt = null;
                ResultSet rs = null;
                String tmp = "0";
                boolean xa = false;

                if ( display.equals("JDBC") ) sb.append("\n");

		//System.out.println("<moana> DataSource Count="+poolCnt);

                for ( int i=0;i<poolCnt;i++ )
                {
                        if ( display.equals("JDBC") )
                        {
                                sb.append("\nJDBC Check : [");
                                sb.append(poolName[i]);
                                sb.append("] : " );
                                sb.append(poolSid[i]);
                                sb.append(" = ");
                        }

			//System.out.println("<moana> DataSource["+i+"] Check="+poolName[i]);

                        Driver myDriver = (Driver)Class.forName("weblogic.jdbc.pool.Driver").newInstance();
                        // 1.22: these belong to one pool; they used to keep the value of the pool before
                        tmp = "0";
                        xa = false;

                        if ( poolRuntime[i].equals("Runtime") )
                        {
                                try
                                {
                                        conn = myDriver.connect("jdbc:weblogic:pool:" + poolName[i], null);
                                        stmt = conn.createStatement();

                                        if ( poolURL[i].indexOf("db2") > -1 || poolURL[i].indexOf("DB2") > -1 ) rs = stmt.executeQuery("SELECT 1 FROM SYSIBM.SYSDUMMY1");
                                        else if ( poolURL[i].indexOf("sqlserver") > -1 || poolURL[i].indexOf("SQLSERVER") > -1 ) rs = stmt.executeQuery("select 1");
                                        else rs = stmt.executeQuery("select 1 from dual");

                                        while ( rs.next() )
                                        {
                                                tmp = rs.getString(1);
                                        }

                                        if ( tmp.equals("1") )
                                        {
                                                poolSts[i] = "OK";
                                                if ( display.equals("JDBC") ) sb.append(poolSts[i]);
                                        }
                                }
                                catch(Exception e)
                                {
                                        if ( e.toString().indexOf("Pool Driver doesn't support XA driver") >= 0 )
                                        {
                                                for ( int j=0;j<jdbcConnectionPoolRuntime.length;j++ )
                                                {
                                                        if ( poolName[i].equals(jdbcConnectionPoolRuntime[j].getName()) )
                                                        {
                                                                if ( jdbcConnectionPoolRuntime[j].testPool() == null )
                                                                {
                                                                        poolSts[i] = "OK";
                                                                        xa = true;
                                                                }

                                                                j = jdbcConnectionPoolRuntime.length;
                                                        }
                                                }
                                        }

                                        if ( display.equals("JDBC") ) sb.append(poolSts[i]);
                                        else if ( !xa ) e.printStackTrace();
                                }
                                finally
                                {
                                        // 1.22: every resource is closed on its own, so a failed query returns its connection to the pool
                                        try { if ( rs != null ) rs.close(); } catch(Exception ce) { }
                                        try { if ( stmt != null ) stmt.close(); } catch(Exception ce) { }
                                        try { if ( conn != null ) conn.close(); } catch(Exception ce) { }
                                        rs = null; stmt = null; conn = null;
                                        // the agent takes a response without the metric line as "pool down" and asks again with poolcheck=NO,
                                        // so a failed pool has to end the page with an error (it used to do so by accident, and only for the first pool, with a
                                        // NullPointerException from rs.close())
                                        if ( !display.equals("JDBC") && !"OK".equals(poolSts[i]) )
                                                throw new ServletException("moana pool check failed: " + poolName[i]);
                                }
                        }
                        else if ( poolRuntime[i].equals("NotRuntime") )
                        {
                                if ( display.equals("JDBC") ) sb.append("NotRuntime");
                        }
                }
	}

%>
<html>
<head>
<title>checkWas.jsp for WebLogic 9/10/11 (2026/12/02, Version 1.22)</title>
</head>
<body bgcolor=darkorange marginheight="0" marginwidth="0" topmargin="0" leftmargin="0">
<%=dateStr%><br>
<%
if ( display == null || display.equals("") || display.equals("null") )
{
%>
<table width="100%" height="100%">
<tr><td align=center><H1>WAS check <%=wasSts%>!</H1></td></tr>
<tr><td align=center><H2>
<%	
	for ( int i=0;i<poolCnt;i++ )
	{
%>
WAS=<%=wasSts%>,POOL=<%=poolSts[i]%>,DB=<%=poolSid[i]+"\n"%>
<%
	}
%>
</H2></td></tr>
</table>
<%
}
else if ( display.equals("simple") )
{
	out.println(simple);
	out.println("<!--");
	for ( int inx=0;inx<jdbcRTName.size();inx++ )
	{
		out.println( jdbcRTName.get(inx) + " = " + jdbcRTURL.get(inx) );
	}
	out.println("-->");
}
else if ( display.equals("THREAD") )
{
	out.println("<pre>");
        out.println(sbt.toString());
        out.println("</pre>");
}
else
{
	out.println("<pre>");
	out.println(sb.toString());
	out.println("</pre>");
}
%>
</body>
</html>
