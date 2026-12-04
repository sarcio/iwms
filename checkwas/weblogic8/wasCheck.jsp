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
<%!
        private String getCurrentRequestStartTime
        (
                long    a,
                long    b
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
        int poolCnt = 0;
        String wasSts = "OK";
        String[] poolRuntime = {""};
        String[] poolSts = {"DOWN"};
        String[] poolName = {""};
        String[] poolURL = {""};
        String[] poolSid = {""};
        String[] poolDriver = {""};
        String simple = "";
        StringBuffer sb = new StringBuffer();
        StringBuffer sbt = new StringBuffer();
        String display = request.getParameter("display");
        String poolcheck = request.getParameter("poolcheck");

        java.util.Date date = new java.util.Date();
        java.text.SimpleDateFormat dateFormat = new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
        String dateStr = dateFormat.format(date);
        String listen_ip = request.getParameter("listen_ip");
        String listen_port = request.getParameter("listen_port");
        String console_id = request.getParameter("console_id");
        String console_pw = request.getParameter("console_pw");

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
                Set jvmBeans = home.getMBeansByType("JVMRuntime");
                sb.append("\nJVMHeapInfo:\n----------------------------");
                sb.append("\njvmBeans.size()=");
                sb.append(jvmBeans.size());
                JVMRuntimeMBean[] beans_jvm = (JVMRuntimeMBean[])jvmBeans.toArray(new JVMRuntimeMBean[0]);

                cnt = beans_jvm.length;
                if( cnt > 0 )
                {
                        simple += " memory:";
                        for(int i=0;i<cnt;i++)
                        {
                                if ( display != null && (display.indexOf("memory") >= 0 || display.equals("ALL")))
                                {
                                        sb.append("\n\ngetName=");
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

                sb.append("\n\nThreadPoolInfo:\n----------------------------");
                sb.append("\nexecBeans.size()="+execBeans.size());
                ExecuteQueueRuntimeMBean[] beans_exe = (ExecuteQueueRuntimeMBean[])execBeans.toArray(new ExecuteQueueRuntimeMBean[0]);

                cnt = beans_exe.length;
                if( cnt > 0 )
                {
                        for ( int i=0;i<cnt;i++ )
                        {
                                if ( ( beans_exe[i].getName()).equals("weblogic.kernel.Default") )
                                {
                                        simple += " thread:";
                                        if ( display != null && ( display.equals("THREAD") || display.equals("ALL") ) )
                                        {
                                                sb.append("\n\ngetName="+beans_exe[i].getName());
                                                sb.append("\ngetExecuteThreadTotalCount=");
                                                sb.append(beans_exe[i].getExecuteThreadTotalCount());
                                                sb.append("\ngetExecuteThreadExecuteCount=");
                                                sb.append(beans_exe[i].getExecuteThreadTotalCount()-beans_exe[i].getExecuteThreadCurrentIdleCount());
                                                sb.append("\ngetPendingRequestOldestTime=");
                                                sb.append(beans_exe[i].getPendingRequestOldestTime());
                                                sb.append("\ngetPendingRequestCurrentCount=");
                                                sb.append(beans_exe[i].getPendingRequestCurrentCount());

                                                sb.append("\n\nThreadInfo:\n----------------------------");

                                                ExecuteThread[] execs = beans_exe[i].getExecuteThreads();
                                                for( int j=0; j<execs.length; j++)
                                                {
                                                        sb.append("\n\ngetName=");
                                                        sb.append(execs[j].getName());
                                                        sb.append("\ngetServicedRequestTotalCount=");
                                                        sb.append(execs[j].getServicedRequestTotalCount());
                                                        sb.append("\ngetCurrentRequest=");

                                                        if ( !( execs[j].getCurrentRequest() == null || execs[j].getCurrentRequest().equals("null") ) )
                                                        {
                                                                sb.append("\n<b>"+execs[j].getCurrentRequest()+"</b>");

                                                                if ( display.equals("THREAD") )
                                                                {
                                                                        sbt.append("\nName=");
                                                                        sbt.append(execs[j].getName());
                                                                        sbt.append(" Request=");
                                                                        sbt.append(execs[j].getCurrentRequest());
                                                                        sbt.append(" Time=");
                                                                        sbt.append(System.currentTimeMillis()-execs[j].getCurrentRequestStartTime());
                                                                }
                                                        }

                                                        if ( execs[j].getCurrentRequestStartTime() > 0 )
                                                        {
                                                                sb.append("\ngetCurrentRequestStartTime=");
                                                                sb.append(System.currentTimeMillis()-execs[j].getCurrentRequestStartTime());
                                                                sb.append(getCurrentRequestStartTime(System.currentTimeMillis(),execs[j].getCurrentRequestStartTime()));
                                                        }
                                                }
                                        }
                                        simple += (beans_exe[i].getExecuteThreadTotalCount()-beans_exe[i].getExecuteThreadCurrentIdleCount())+"/"+beans_exe[i].getExecuteThreadTotalCount()+" ";
                                }
                        }
                }
// JDBCConnectionPoolRuntime
                Set poolBeans = home.getMBeansByType("JDBCConnectionPoolRuntime");

                sb.append("\n\nJDBCInfo:\n----------------------------");
                sb.append("\npoolBeans.size()="+poolBeans.size());
                JDBCConnectionPoolRuntimeMBean[] beans_pool = (JDBCConnectionPoolRuntimeMBean[])poolBeans.toArray(new JDBCConnectionPoolRuntimeMBean[0]);

                cnt = beans_pool.length;
                if( cnt > 0 )
                {
                        poolDriver = new String[cnt];
                        simple += " pool:";
                        for(int i=0;i<cnt;i++)
                        {
                                if ( display != null && (display.indexOf("pool") >= 0 || display.equals("ALL")) )
                                {
                                        sb.append("\n\ngetName=");
                                        sb.append(beans_pool[i].getName());
                                        sb.append(" (");

                                        if ( beans_pool[i].getState().indexOf("Unhealth") >= 0 ) sb.append("<b>"+beans_pool[i].getState()+"</b>");
                                        else sb.append(beans_pool[i].getState());

                                        sb.append(")\ngetVersionJDBCDriver=");
                                        sb.append(beans_pool[i].getVersionJDBCDriver());
                                        sb.append("\ngetMaxCapacity=");
                                        sb.append(beans_pool[i].getMaxCapacity());
                                        sb.append("\ngetActiveConnectionsCurrentCount=");
                                        sb.append(beans_pool[i].getActiveConnectionsCurrentCount());
                                        sb.append("\ngetLeakedConnectionCount=");
                                        sb.append(beans_pool[i].getLeakedConnectionCount());
                                }
                                simple += beans_pool[i].getName()+":"+beans_pool[i].getActiveConnectionsCurrentCount()+"/"+beans_pool[i].getMaxCapacity()+" ";
                        }
                }
// JDBCConnectionPoolConfig
                Set cBeans = home.getMBeansByType("JDBCConnectionPoolConfig");
                System.out.println(dateStr+" " + request.getRemoteAddr() + " cBeans.size()="+cBeans.size());
                JDBCConnectionPoolMBean[] beans = (JDBCConnectionPoolMBean[])cBeans.toArray(new JDBCConnectionPoolMBean[0]);

                poolCnt = beans.length;
                if ( poolCnt > 0 )
                {
                        poolRuntime = new String[poolCnt];
                        poolSts = new String[poolCnt];
                        poolName = new String[poolCnt];
                        poolURL = new String[poolCnt];
                        poolSid = new String[poolCnt];

                        for ( int i=0;i<poolCnt;i++ )
                        {
                                poolRuntime[i] = "NotRuntime";
                                poolSts[i] = "DOWN";
                                poolName[i] = beans[i].getName();
                                poolURL[i] = beans[i].getURL();
                                poolSid[i] = poolURL[i].substring(poolURL[i].lastIndexOf('@')+1);

                                for ( int j=0;j<cnt; j++ )
                                {
                                        if ( poolName[i].equals(beans_pool[j].getName()) )
                                        {
                                                poolRuntime[i] = "Runtime";
                                                poolDriver[i] = beans_pool[j].getVersionJDBCDriver();
                                                j = cnt;
                                        }
                                }
                        }
                }
        }
        catch(Exception e)
        {
//              e.printStackTrace();
        }
        finally
        {
                try
                {
                        if ( ctx != null ) ctx.close();
                }
                catch (Exception e) { }
        }

        if ( poolCnt > 0 && ( poolcheck == null || !( poolcheck.equals("NO") || poolcheck.equals("no") ) ) )
        {
                java.sql.Connection conn = null;
                Statement stmt = null;
                ResultSet rs = null;
                String tmp = "0";
                boolean xa = false;

                if ( display.equals("JDBC") ) sb.append("\n");

                for ( int i=0; i<poolCnt; i++ )
                {
                        if ( display.equals("JDBC") )
                        {
                                sb.append("\nJDBC Check : [");
                                sb.append(poolName[i]);
                                sb.append("] : " );
                                sb.append(poolSid[i]);
                                sb.append(" = ");
                        }

                        Driver myDriver = (Driver)Class.forName("weblogic.jdbc.pool.Driver").newInstance();
                        // 1.12: these belong to one pool; they used to keep the value of the pool before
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

                                        if( tmp.equals("1") )
                                        {
                                                poolSts[i] = "OK";
                                                if ( display.equals("JDBC") ) sb.append(poolSts[i]);
                                        }
                                }
                                catch(Exception e)
                                {
                                        if ( e.toString().indexOf("Pool Driver doesn't support XA driver") >= 0 )
                                        {
                                                Set poolBeans = home.getMBeansByType("JDBCConnectionPoolRuntime");
                                                JDBCConnectionPoolRuntimeMBean[] beans_pool = (JDBCConnectionPoolRuntimeMBean[])poolBeans.toArray(new JDBCConnectionPoolRuntimeMBean[0]);

                                                for ( int j=0;j<beans_pool.length;j++ )
                                                {
                                                        if ( poolName[i].equals(beans_pool[j].getName()) )
                                                        {
                                                                if ( beans_pool[j].testPool() == null )
                                                                {
                                                                        poolSts[i] = "OK";
                                                                        xa = true;
                                                                }

                                                                j = beans_pool.length;
                                                        }
                                                }
                                        }

                                        if ( display.equals("JDBC") ) sb.append(poolSts[i]);
                                        else if ( !xa ) e.printStackTrace();
                                }
                                finally
                                {
                                        // 1.12: every resource is closed on its own, so a failed query returns its connection to the pool
                                        try { if ( rs != null ) rs.close(); } catch(Exception ce) { }
                                        try { if ( stmt != null ) stmt.close(); } catch(Exception ce) { }
                                        try { if ( conn != null ) conn.close(); } catch(Exception ce) { }
                                        rs = null; stmt = null; conn = null;
                                        // the agent takes a response without the metric line as "pool down" and asks again with poolcheck=NO,
                                        // so a failed pool has to end the page with an error (it used to do so by accident, and only for the
                                        // first pool, with a NullPointerException from rs.close())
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
<title>checkWas.jsp for WebLogic 8.1 (2026/12/02, Version 1.12)</title>
</head>
<body bgcolor="darkorange" marginheight="0" marginwidth="0" topmargin="0" leftmargin="0">
<%=dateStr%><br>
<%
if ( display == null || display.equals("") || display.equals("null") )
{
%>
<table width="100%" height="100%">
<tr><td align="center"><H1>WAS check <%=wasSts%>!</H1></td></tr>
<tr><td align="center"><H2>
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
