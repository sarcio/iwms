<%@ page session="false" language="java" import="java.io.*"%>
<%@ page import="java.sql.*"%>
<%@ page import="java.lang.*"%>
<%@ page import="java.lang.management.*"%>
<%@ page import="java.util.*"%>
<%@ page import="java.rmi.RemoteException"%>
<%@ page import="javax.naming.*"%>
<%@ page import="weblogic.management.*"%>
<%@ page import="weblogic.management.configuration.*"%>
<%@ page import="weblogic.management.runtime.*"%>
<%@ page import="weblogic.management.mbeanservers.runtime.*"%>
<%@ page import="javax.management.*"%>
<%@ page import="javax.management.remote.*"%>
<%@ page contentType="text/html; charset=EUC-KR"%>
<%!
        private String getCurrentRequestStartTime(long a, long b) {
                String r = " (";

                if (a - b > 1000 * 60 * 60)
                        r = r + (a - b) / (1000 * 60 * 60) + " hours)";
                else if (a - b > 1000 * 60)
                        r = r + (a - b) / (1000 * 60) + " mins)";
                else if (a - b > 1000)
                        r = r + (a - b) / (1000) + " secs)";
                else
                        r = r + (a - b) + " msecs)";

                return r;
        }
%>
<%
        java.util.Date date = new java.util.Date();
        java.text.SimpleDateFormat dateFormat =
                new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
        String dateStr = dateFormat.format(date);
        String display = request.getParameter("display");
        String poolcheck = request.getParameter("poolcheck");
        String listen_ip = request.getParameter("listen_ip");
        String listen_port = request.getParameter("listen_port");
        String console_id = request.getParameter("console_id");
        String console_pw = request.getParameter("console_pw");
        boolean isAll = false;
        boolean isThread = false;
        boolean isSimple = false;
        if (display == null ) { }
        else if (display.toLowerCase().equals("all"))
                isAll = true;
        else if (display.toLowerCase().equals("thread"))
                isThread = true;
        else if (display.toLowerCase().equals("simple"))
                isSimple = true;
%>
<html>
<head>
<title>checkWas.jsp for WebLogic 12.1 (2015/11/12, Version 1.33)</title>
</head>
<body bgcolor=darkorange marginheight="0" marginwidth="0" topmargin="0" leftmargin="0">
<%=dateStr%><br>
<div id="dbSts"></div>
<%
        if (isAll || isThread) out.print("<pre>");
        String simple = "";
        int poolRuntimeCnt = 0;
        int poolCnt = 0;
        String wasSts = "OK";
        String dbSts = "OK";
        String jvmName = "";
        String[] poolRuntime = { "" };
        String[] poolSts = { "DOWN" };
        String[] poolName = { "" };
        String[] poolDriver = { "" };
        String[] poolProduct = { "" };
        StringBuffer sbt = new StringBuffer();
        MBeanServerConnection connection;
        JMXConnector connector = null;

        try {
                ObjectName service = new ObjectName(
                        "com.bea:Name=RuntimeService,Type=weblogic.management.mbeanservers.runtime.RuntimeServiceMBean");

                String protocol = "t3";
                String jndiroot = "/jndi/";
                String mserver = "weblogic.management.mbeanservers.runtime";

                JMXServiceURL serviceURL = new JMXServiceURL(protocol, listen_ip,
                        Integer.parseInt(listen_port), jndiroot + mserver);
                Hashtable h = new Hashtable();
                h.put(Context.SECURITY_PRINCIPAL, console_id);
                h.put(Context.SECURITY_CREDENTIALS, console_pw);
                h.put(JMXConnectorFactory.PROTOCOL_PROVIDER_PACKAGES, "weblogic.management.remote");
                connector = JMXConnectorFactory.connect(serviceURL, h);
                connection = connector.getMBeanServerConnection();

                ObjectName serverRuntime = (ObjectName)connection.getAttribute(service, "ServerRuntime");
                ObjectName jvmRuntime = (ObjectName)connection.getAttribute(serverRuntime, "JVMRuntime");

                if (isAll) out.print("\nJVMHeapInfo:\n----------------------------");
                else if (isSimple) simple += " memory:";

                if (jvmRuntime != null) {
                        jvmName = (String)connection.getAttribute(jvmRuntime, "Name");
                        long heapMax = 0;
                        long heapCur = 0;
                        long heapFre = 0;

                        if (display != null && ( isAll
                                || display.indexOf("memory") >= 0
                                || display.equals("simple"))) {
                                heapMax =
                                        (Long)connection.getAttribute(jvmRuntime,"HeapSizeMax") / (1024 * 1024);
                                heapCur =
                                        (Long)connection.getAttribute(jvmRuntime,"HeapSizeCurrent") / (1024 * 1024);
                                heapFre =
                                        (Long)connection.getAttribute(jvmRuntime,"HeapFreeCurrent") / (1024 * 1024);

                                if (isAll) {
                                        out.print("\nName=");
                                        out.print(jvmName);
                                        out.print("\nHeapSizeMax=");
                                        out.print(heapMax);
                                        out.print("\nHeapFreeCurrent=");
                                        out.print(heapCur);
                                        out.print("\nHeapFreeCurrent=");
                                        out.print(heapFre);
                                } // if
                        } // if
                        if (isSimple) simple += heapFre + "/" + heapMax + " ";
                } // if

                ObjectName threadPoolRuntime =
                        (ObjectName)connection.getAttribute(serverRuntime, "ThreadPoolRuntime");

                if (threadPoolRuntime != null) {
                        if (isAll) out.print("\n\nThreadPoolInfo:\n----------------------------");
                        else if (isSimple) simple += " thread:";
                        int actThreads = 0;
                        int maxThreads = 0;

                        String[] threadPoolRuntimeMethods = { "ExecuteThreadTotalCount", "ExecuteThreadIdleCount" };

                        for ( String method : threadPoolRuntimeMethods )  {
                                if (isAll)
                                        out.print("\n"+method+"="+connection.getAttribute(threadPoolRuntime, method));
                                if (method.equals("ExecuteThreadTotalCount"))
                                        maxThreads = (int)connection.getAttribute(threadPoolRuntime, method);
                                else if (method.equals("ExecuteThreadIdleCount"))
                                        actThreads = maxThreads - (int)connection.getAttribute(threadPoolRuntime, method);
                        } // for
                        out.print("\n");

                        ExecuteThread[] executeThreads =
                                (ExecuteThread[])connection.getAttribute(threadPoolRuntime, "ExecuteThreads");

                        for (int inx = 0; inx < executeThreads.length; inx++) {
                                if ( display == null ) { }
                                else if (isAll) {
                                        out.print("\n[" + inx + "] Name=");
                                        out.print(executeThreads[inx].getName());

                                        if (!(executeThreads[inx].getCurrentRequest() == null
                                                || executeThreads[inx].getCurrentRequest().equals("null"))) {
                                                out.print("\nCurrentRequest=");
                                                out.print("<b>" + executeThreads[inx].getCurrentRequest().replace("\n", "").replace("\r", "") + "</b>");
                                                if (executeThreads[inx].getApplicationName() != null)
                                                        out.print("\nApplicationName=" + executeThreads[inx].getApplicationName());
                                                if (executeThreads[inx].getModuleName() != null)
                                                        out.print("\nModuleName=" + executeThreads[inx].getModuleName());
                                                out.print("\nCurrentRequestStartTime="+ (System.currentTimeMillis() - executeThreads[inx].getCurrentRequestStartTime()));
                                                out.print(getCurrentRequestStartTime(System.currentTimeMillis(),executeThreads[inx].getCurrentRequestStartTime()));
                                                if (executeThreads[inx].isStuck()) out.print("\nStuck=<b>stuck</b> working");
                                        } // if
                                        out.print("\n");
                                } else if (isThread) {
                                        out.print("\nName=");
                                        out.print(executeThreads[inx].getName());
                                        out.print(" Request=");
                                        out.print(executeThreads[inx].getCurrentRequest());
                                        out.print(" Time=");
                                        out.print(System.currentTimeMillis() - executeThreads[inx].getCurrentRequestStartTime());
                                } // if
                        } // for
                        if (isSimple) simple += actThreads+"/"+maxThreads+" ";
                }

                ObjectName jdbcServiceRuntime =
                        (ObjectName)connection.getAttribute(serverRuntime, "JDBCServiceRuntime");

                ObjectName[] jdbcDataSourceRuntime =
                        (ObjectName[])connection.getAttribute(jdbcServiceRuntime,"JDBCDataSourceRuntimeMBeans");

                if (isAll) out.print("\n\nJDBCInfo:\n----------------------------");

                poolCnt = jdbcDataSourceRuntime.length;
                System.out.println("<moana> DataSource Count=" + poolCnt);

                if (poolCnt > 0 && jdbcDataSourceRuntime != null) {
                        if (isSimple) simple += " pool:";
                        poolDriver = new String[poolCnt];
                        poolRuntime = new String[poolCnt];
                        poolSts = new String[poolCnt];
                        poolName = new String[poolCnt];
                        poolProduct = new String[poolCnt];
                        int[] maxConn = new int[poolCnt];
                        int[] actConn = new int[poolCnt];

                        for (int inx = 0; inx < poolCnt; inx++) {
                                poolDriver[inx] = (String)connection.getAttribute(jdbcDataSourceRuntime[inx],"VersionJDBCDriver");
                                poolRuntime[inx] = "NotRuntime";
                                poolSts[inx] = (String)connection.getAttribute(jdbcDataSourceRuntime[inx],"State");
                                poolName[inx] = (String)connection.getAttribute(jdbcDataSourceRuntime[inx],"Name");

                                /*
                                try {
                                        poolProduct[inx] =
                                                (String)connection.getAttribute(jdbcDataSourceRuntime[inx],"DatabaseProductName");
                                } catch(RemoteException e) { }
                                */


                                ObjectName jdbcSystemResource =
                                        new ObjectName("com.bea:Name=" + poolName[inx] + ",Type=JDBCSystemResource");
                                ObjectName jdbcDataSourceBean =
                                        (ObjectName)connection.getAttribute(jdbcSystemResource, "JDBCResource");
                                ObjectName jdbcConnectionPoolParams =
                                        (ObjectName)connection.getAttribute(jdbcDataSourceBean, "JDBCConnectionPoolParams");
                                maxConn[inx] =
                                        (int)connection.getAttribute(jdbcConnectionPoolParams, "MaxCapacity");
                                actConn[inx] =
                                        (int)connection.getAttribute(jdbcDataSourceRuntime[inx],"ActiveConnectionsCurrentCount");

                                if (isAll) {
                                        out.print("\nName=");
                                        out.print(poolName[inx]);
                                        out.print("\nState=");
                                        out.print(poolSts[inx]);
                                        out.print("\nDriver=");
                                        out.print(poolDriver[inx]);
                                        out.print("\nMax=");
                                        out.print(maxConn[inx]);
                                        out.print("\nActive=");
                                        out.print(actConn[inx]);
                                        out.print("\n");
                                }
                                else if (isSimple)
                                        simple += poolName[inx].replace("/","&#47")+":"+actConn[inx]+"/"+maxConn[inx]+" ";
                        } // for
                } // if

                if (isAll || isThread) out.print("</pre>");
        } catch(Exception e) {
                e.printStackTrace();
        } finally {
                try {
                        connector.close();
                }
                catch(Exception e) {
                        e.printStackTrace();
                }
                finally { }
        }

        if (poolCnt > 0 && (poolcheck == null || !(poolcheck.equals("NO") || poolcheck .equals("no")))) {
                java.sql.Connection conn = null;
                Statement stmt = null;
                ResultSet rs = null;
                String tmp = "0";
                boolean xa = false;

                if (display.equals("JDBC")) out.print("\n");

                for (int inx = 0; inx < poolCnt; inx++) {
                        if (display.equals("JDBC")) {
                                out.print("\nJDBC Check : [");
                                out.print(poolName[inx]);
                                out.print("] = ");
                        }

                        //System.out.println("<moana> DataSource[" + inx + "] Check="+ poolName[inx]);
                        Driver myDriver =
                                (Driver)Class.forName("weblogic.jdbc.pool.Driver").newInstance();

                        try {
                                conn = myDriver.connect("jdbc:weblogic:pool:" + poolName[inx], null);
                                stmt = conn.createStatement();

                                if (poolDriver[inx].toLowerCase().indexOf("db2") > -1)
                                        rs = stmt.executeQuery("SELECT 1 FROM SYSIBM.SYSDUMMY1");
                                else if (poolDriver[inx].toLowerCase().indexOf("oracle") > -1)
                                        rs = stmt.executeQuery("select 1 from dual");
                                else
                                        rs = stmt.executeQuery("select 1");

                                while (rs.next()) {
                                        tmp = rs.getString(1);
                                }

                                if (tmp.equals("1")) {
                                        poolSts[inx] = "OK";
                                        if (display.equals("JDBC")) out.print(poolSts[inx]);
                                }
                        } catch (Exception e) {
                                if ( dbSts.equals("OK") )
                                        out.print("<script type=\"text/javascript\">document.getElementById(\"dbSts\").innerHTML = \"<h1>DB Check Error!</h1>\"</script>");
                                //e.printStackTrace();
                                if (e.toString().indexOf("Pool Driver doesn't support XA driver") >= 0) {
                                        poolSts[inx] = "XA";
                                        xa = true;
                                }

                                if (display.equals("JDBC"))
                                        out.print(poolSts[inx]);
                                else if (!xa)
                                        e.printStackTrace();
                        } finally {
                                if (display.equals("JDBC") || xa) {
                                        if (rs != null)
                                                rs.close();
                                        if (stmt != null)
                                                stmt.close();
                                        if (conn != null)
                                                conn.close();
                                } else {
                                        rs.close();
                                        stmt.close();
                                        conn.close();
                                }
                        }
                }
        }
%>
<%
        if (display == null || display.equals("") || display.equals("null")) {
%>
<table width="100%" height="100%">
                <tr>
                        <td align=center>
                        <h1>WAS check <%=wasSts%>!</h1>
                        </td>
                </tr>
                <tr>
                        <td align=center><H2>
<%
                for (int inx = 0; inx < poolCnt; inx++) {
%>
                                WAS=<%=wasSts%>,POOL=<%=poolSts[inx]%>,DB=<%=poolName[inx] + "\n"%>
<%
                }
%>
                                </H2></td>
                </tr>
</table>
<%
        } else if (isSimple) {
                out.println(simple);
                out.println("<!--");
                for (int inx = 0; inx < poolCnt; inx++) {
                        out.println(poolName[inx]);
                }
                out.println("-->");
        } else if (isThread) {
                //
        }
%>
</body>
</html>
