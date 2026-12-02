<%@ page language="java" import="java.io.*" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.lang.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="weblogic.management.*" %>
<%@ page import="weblogic.management.configuration.*" %>
<%@ page import="weblogic.management.runtime.*" %>
<%@ page import="javax.management.*" %>
<%@ page contentType="text/html; charset=EUC-KR" %>
<%
	javax.naming.Context ctx = null;
	weblogic.management.MBeanHome home = null;
	WebLogicMBean[] pools = null;

	int cnt = 0;
	int poolCnt = 0;
	String wasSts = "OK";
	String[] poolSts = {"DOWN"};
	String[] poolName = {""};
	String[] poolURL = {""};
	String[] poolSid = {""};
        String[] poolDriver = {""};
	String tmp = "0";
	String simple = "";
	StringBuffer sb = new StringBuffer();
	StringBuffer sbt = new StringBuffer();
	String display = request.getParameter("display");
	String poolcheck = request.getParameter("poolcheck");
//	out.println("display="+display);

	java.util.Date date = new java.util.Date();
	java.text.SimpleDateFormat dateFormat = new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
	String dateStr = dateFormat.format(date);

	try
	{
		ctx = new InitialContext();
		home = (MBeanHome)ctx.lookup(MBeanHome.LOCAL_JNDI_NAME);
// JVMRuntime
		Set jvmBeans = home.getMBeansByType("JVMRuntime");
		sb.append("\nJVMHeapInfo:\n----------------------------");
		JVMRuntimeMBean[] beans_jvm = (JVMRuntimeMBean[])jvmBeans.toArray(new JVMRuntimeMBean[0]);

		cnt = beans_jvm.length;
		if( cnt > 0 )
		{
			simple += " memory:";
			for(int i=0;i<cnt;i++)
			{
				if( display != null &&  (display.indexOf("memory") >= 0 || display.equals("ALL")))
				{
					sb.append("\ngetName=");
					sb.append(beans_jvm[i].getName());
					sb.append("\ngetHeapSizeCurrent=");
 					sb.append(beans_jvm[i].getHeapSizeCurrent()/1024/1024);
					sb.append("\ngetHeapFreeCurrent=");
					sb.append(beans_jvm[i].getHeapFreeCurrent()/1024/1024);
				}
				simple += beans_jvm[i].getHeapFreeCurrent()/1024/1024+"/"+beans_jvm[i].getHeapSizeCurrent()/1024/1024+" ";
			}
		}
// ExecuteQueueRuntime
		Set execBeans = home.getMBeansByType("ExecuteQueueRuntime");
		sb.append("\n\nexecBeans.size()="+execBeans.size());
		ExecuteQueueRuntimeMBean[] beans_exe = (ExecuteQueueRuntimeMBean[])execBeans.toArray(new ExecuteQueueRuntimeMBean[0]);

		Set execCBeans = home.getMBeansByType("ExecuteQueueConfig");
		ExecuteQueueMBean[] beans_exec = (ExecuteQueueMBean[])execCBeans.toArray(new ExecuteQueueMBean[0]);
		int getThreadCount = 0;
		cnt = beans_exec.length;
		if( cnt > 0 )
		{
			for(int i=0;i<cnt;i++)
			{
				if ( (beans_exec[i].getName()).equals("default") )
				{
					sb.append("\ngetThreadCount="+beans_exec[i].getThreadCount());
					getThreadCount = beans_exec[i].getThreadCount();
				}
			}
		}

		cnt = beans_exe.length;
		if( cnt > 0 )
		{
			for(int i=0;i<cnt;i++)
			{
				if ( ( beans_exe[i].getName() ).equals("default") )
				{
					sb.append("\n\nThreadPoolInfo:\n----------------------------");
					simple += " thread:";
					if ( display != null &&  (display.indexOf("THREAD") >= 0 || display.equals("ALL")) )
					{
						sb.append("\n\ngetName="+beans_exe[i].getName());
						sb.append("\ngetExecuteThreadCurrentIdleCount=");
						sb.append(beans_exe[i].getExecuteThreadCurrentIdleCount());

						ExecuteThread[] execs = beans_exe[i].getExecuteThreads();
						for( int j=0; j<execs.length; j++)
						{
							sb.append("\n\ngetName=");
							sb.append(execs[j].getName());
							sb.append("\ngetCurrentRequest=");
		
							if ( !( execs[j].getCurrentRequest() == null || execs[j].getCurrentRequest().equals("null") ) )
							{
								sb.append("<b>"+execs[j].getCurrentRequest()+"</b>");
								sb.append("\ngetLastRequest=");
								sb.append(execs[j].getLastRequest());

								if ( display.equals("THREAD") )
                                                                {
                                                                        sbt.append("\nName=");
                                                                        sbt.append(execs[j].getName());
                                                                        sbt.append(" Request=");
                                                                        sbt.append(execs[j].getCurrentRequest());
                                                                        sbt.append(" Time=");
                                                                }
							}

						}
					}
					simple += (getThreadCount - beans_exe[i].getExecuteThreadCurrentIdleCount())+"/"+getThreadCount+" ";
				}
			}
		}
// JDBCConnectionPoolRuntime
		Set poolBeans = home.getMBeansByType("JDBCConnectionPoolRuntime");
		sb.append("\n\nJDBCInfo:\n----------------------------");
		sb.append("\n\npoolBeans.size()="+poolBeans.size());
		JDBCConnectionPoolRuntimeMBean[] beans_pool = (JDBCConnectionPoolRuntimeMBean[])poolBeans.toArray(new JDBCConnectionPoolRuntimeMBean[0]);

		cnt = beans_pool.length;
		if( cnt > 0 )
		{
			simple += " pool:";
			for(int i=0;i<cnt;i++)
			{
				if( display != null && (display.indexOf("pool") >= 0 || display.equals("ALL")))
				{
					sb.append("\n\ngetName=");
					sb.append(beans_pool[i].getName());
					sb.append("\ngetMaxCapacity=");
					sb.append(beans_pool[i].getMaxCapacity());
					sb.append("\ngetActiveConnectionsCurrentCount=");
					sb.append(beans_pool[i].getActiveConnectionsCurrentCount());
				}
				simple += beans_pool[i].getName()+":"+beans_pool[i].getActiveConnectionsCurrentCount()+"/"+beans_pool[i].getMaxCapacity()+" ";
			}
		}
// JDBCConnectionPoolConfig
		Set cBeans = home.getMBeansByType("JDBCConnectionPoolConfig");
		System.out.println(dateStr+" " + request.getRemoteAddr() + " cBeans.size()="+cBeans.size());
		JDBCConnectionPoolMBean[] beans = (JDBCConnectionPoolMBean[])cBeans.toArray(new JDBCConnectionPoolMBean[0]);

		poolCnt = beans.length;
		if( poolCnt > 0 )
		{
			poolSts = new String[poolCnt];
			poolName = new String[poolCnt];
			poolURL = new String[poolCnt];
			poolSid = new String[poolCnt];
			poolDriver = new String[poolCnt];

			for(int i=0;i<poolCnt;i++)
			{
				poolSts[i] = "DOWN";
				poolName[i] = beans[i].getName();
				poolURL[i] = beans[i].getURL();
				poolSid[i] = poolURL[i].substring(poolURL[i].lastIndexOf('@')+1);

                                for ( int j=0;j<cnt; j++ )
                                {
                                        if ( poolName[i].equals(beans_pool[j].getName()) )
                                        {
                                                poolDriver[i] = beans_pool[j].getVersionJDBCDriver();
                                                j = cnt;
                                        }
                                }
			}
		}
	}
	catch(Exception e)
	{
//		e.printStackTrace();
	}
	finally
	{
		try{if(ctx!=null)ctx.close();}catch(Exception e){}
	}
%>
<%
	if ( display != null && poolCnt > 0 && ( poolcheck == null || !( poolcheck.equals("NO") || poolcheck.equals("no") ) ) )
	{
        	java.sql.Connection conn = null;
        	Statement stmt = null;
        	ResultSet rs = null;

		if ( display.equals("JDBC") ) sb.append("\n");

		for(int i=0;i<poolCnt;i++)
		{
			if ( display.equals("JDBC") )
                        {
                                sb.append("\nJDBC Check : [");
                                sb.append(poolName[i]);
                                sb.append("] : " );
                                sb.append(poolSid[i]);
                                sb.append(" = ");
                        }

			try
			{
				Driver myDriver = (Driver)Class.forName("weblogic.jdbc.pool.Driver").newInstance();

				conn = myDriver.connect("jdbc:weblogic:pool:" + poolName[i], null);
				stmt = conn.createStatement();
				rs = stmt.executeQuery("select 1 from dual");

				while ( rs.next() )
				{
					tmp = rs.getString(1);
				}

                                if( tmp.equals("1") )
                                {
                                	poolSts[i] = "OK";

                                        if ( display.equals("JDBC") ) sb.append(poolSts[i]);
                                }
			}
			catch(Exception e)
			{
				if ( display.equals("JDBC") ) sb.append("DOWN");
//				e.printStackTrace();
			}
			finally
			{
                                if ( display.equals("JDBC") )
                                {
                                        try { if ( rs != null ) rs.close(); } catch(Exception e) {}
                                        try { if ( stmt != null ) stmt.close(); } catch(Exception e) {}
                                        try { if ( conn != null ) conn.close(); } catch(Exception e) {}
                                }
                                else
                                {
                                        rs.close();
                                        stmt.close();
                                        conn.close();
                                }
			}
		}
	}
%>
<html>
<head>
<title>checkWas.jsp for WebLogic 6.1 (2012/02/09, Version 1.11)</title>
</head>
<body bgcolor=darkorange marginheight="0" marginwidth="0" topmargin="0" leftmargin="0">
<%=dateStr%><br>
<%
if( display == null || display.equals("") || display.equals("null") )
{
%>
<table width="100%" height="100%">
<tr><td align=center><H1>WAS check <%=wasSts%>!</H1></td></tr>
<tr><td align=center><H2>
<%
	for(int i=0;i<poolCnt;i++)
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
	for(int i=0;i<poolCnt;i++)
	{
		out.println( poolName[i] + " = " + poolSid[i] );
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
