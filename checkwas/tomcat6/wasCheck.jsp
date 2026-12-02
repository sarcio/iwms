<%@ page language="java" contentType="text/html; charset=EUC-KR" pageEncoding="EUC-KR"%>
<%@ page import="java.lang.management.*" %>
<%@ page import="javax.management.*" %>
<%@ page import="java.util.*" %>
<%
        String v_disp = request.getParameter("display");
        String v_prod = request.getParameter("product");
        String v_thrd = request.getParameter("bizthrd");

        if ( v_prod == null || v_prod.equals("") || v_prod.equals("null") ) v_prod = "TCT";
        else v_prod = v_prod.toUpperCase();

        java.util.Date date = new java.util.Date();
        java.text.SimpleDateFormat dateFormat = new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
        String dateStr = dateFormat.format(date);

        StringBuffer sb = new StringBuffer();

        Runtime rt = Runtime.getRuntime();

        MemoryMXBean memMXBean = ManagementFactory.getMemoryMXBean();
        OperatingSystemMXBean osMXBean = ManagementFactory.getOperatingSystemMXBean();
        RuntimeMXBean rtMXBean = ManagementFactory.getRuntimeMXBean();
        ThreadMXBean thrdMXBean = ManagementFactory.getThreadMXBean();
        ClassLoadingMXBean clMXBean = ManagementFactory.getClassLoadingMXBean();

        MemoryUsage memUSage = memMXBean.getHeapMemoryUsage();

        if ( v_disp == null || v_disp.equals("") || v_disp.equals("null") )
        {
        }
        else if ( v_disp.equals("INFO") )
        {
                sb.append("\n<b><1> MXBean</b>\n");
                sb.append("Heap Memory Max = " + memUSage.getMax() + "\n");
                sb.append("Heap JVM Init Request = " + memUSage.getInit() + "\n");
                sb.append("OS Architecture = " + osMXBean.getArch() + "\n");
                sb.append("OS Name = " + osMXBean.getName() + "\n");
                sb.append("OS Version = " + osMXBean.getVersion() + "\n");
                sb.append("Processor Number = " + osMXBean.getAvailableProcessors() + "\n");
                sb.append("Total Loaded Classes Count = " + clMXBean.getTotalLoadedClassCount() + "\n");
                sb.append("Current Loaded Classes Count = " + clMXBean.getLoadedClassCount() + "\n");
                sb.append("Unloaded Classes Count = " + clMXBean.getUnloadedClassCount() + "\n");
                sb.append("\n<b><2> System Properties</b>\n");

                Properties prop = System.getProperties();
                Enumeration enu = prop.propertyNames() ;

                while ( enu.hasMoreElements() )
                {
                        String key = (String)enu.nextElement();
                        String val = prop.getProperty(key);
                        sb.append(key);
                        sb.append(" = ");
                        sb.append(val);
                        sb.append("\n");
                }
        }
        else if ( v_disp.equals("ALL") )
        {
                sb.append("\nJVMHeapInfo:\n----------------------------");
                sb.append("\nHeapSizeTotel=");
                sb.append(memUSage.getMax()/1024/1024);
                sb.append("\nHeapSizeCurrentTotal=");
                sb.append(rt.totalMemory()/1024/1024);
                sb.append("\nHeapSizeFree=");
                sb.append(rt.freeMemory()/1024/1024);
                sb.append("\n");

                sb.append("\n\nThreadPoolInfo:\n----------------------------");
                sb.append("\nCurrentThreadCount=");
                sb.append(thrdMXBean.getThreadCount());
                sb.append("\nCurrentDaemonThreadCount=");
                sb.append(thrdMXBean.getDaemonThreadCount());
                sb.append("\nPeakThreadCount=");
                sb.append(thrdMXBean.getPeakThreadCount());
                sb.append("\nTotalStartedThreadCount=");
                sb.append(thrdMXBean.getTotalStartedThreadCount());
                sb.append("\n");

                int maxDepth = 10;

                long[] allThreadIds = thrdMXBean.getAllThreadIds();
                ThreadInfo[] threadInfo = thrdMXBean.getThreadInfo(allThreadIds, maxDepth);

                sb.append("\n\nThreadInfo:\n----------------------------");

                for ( int i=0; i<threadInfo.length; i++)
                {
                	sb.append("\nThread ID=");
                        sb.append(threadInfo[i].getThreadId());
                        sb.append("\nThreadName=");
                       	sb.append(threadInfo[i].getThreadName());
                        sb.append("\nThreadState=");

                        if ( threadInfo[i].getThreadState().toString().equals("RUNNABLE") ) sb.append("<b>RUNNABLE</b>");
                        else sb.append(threadInfo[i].getThreadState());

                        sb.append("\n");
              	}
        }
        else if ( v_disp.equals("ALLTABLE") )
        {
                long[] allThreadIds = thrdMXBean.getAllThreadIds();
                ThreadInfo[] threadInfo = thrdMXBean.getThreadInfo(allThreadIds);

                sb.append("<div style=\"font-size:8pt;\"><table border=\"1\" style=\"border-collapse:collapse\" bordercolor=\"#000000\"");
                sb.append("<tr><td>Thread ID</td><td>Thread Name</td><td>State</td></tr>");

                for ( int i=0; i<threadInfo.length; i++)
                {
                        sb.append("<tr><td>");
                        sb.append(threadInfo[i].getThreadId());
                        sb.append("</td><td>");
                        sb.append(threadInfo[i].getThreadName());
                        sb.append("</td><td>");

                        if ( threadInfo[i].getThreadState().toString().equals("RUNNABLE") ) sb.append("<b>RUNNABLE</b>");
                        else sb.append(threadInfo[i].getThreadState());

                        sb.append("</td><tr>");
                }

                sb.append("</table");
        }
        else if ( v_disp.equals("simple") )
        {
                sb.append(" memory:");
                sb.append(rt.freeMemory()/1024/1024);
                sb.append("/");
		sb.append(memUSage.getMax()/1024/1024);
                //sb.append(r.totalMemory()/1024/1024);
                sb.append("  thread:");

                long[] allThreadIds = thrdMXBean.getAllThreadIds();
               	ThreadInfo[] threadInfo = thrdMXBean.getThreadInfo(allThreadIds);

                int totThrdCnt = 0;
                int actThrdCnt = 0;

                for ( int i=0; i<threadInfo.length; i++)
                {
                      	try
                        {
                               	//sb.append("[");
                                //sb.append(threadInfo[i].getThreadId());
                                //sb.append("] ThreadName=");
                                //sb.append(threadInfo[i].getThreadName());
                                //sb.append(" (");
                                //sb.append(threadInfo[i].getThreadState());
                        	//sb.append(")");
                       	}
                       	catch(Exception ex) { }

                       	totThrdCnt++;
                	if ( threadInfo[i].getThreadState().toString().equals("RUNNABLE") ) actThrdCnt++;
                }

                sb.append(actThrdCnt);
                sb.append("/");
                sb.append(totThrdCnt);
                //sb.append(" pool:");

               	System.out.println(dateStr + " " + request.getRemoteAddr() + " " + actThrdCnt);
        }
%>
<head>
<title>for Tomcat Server J2EE 1.5/6 (Last Update: 2012/12/06, Version 1.22)</title>
</head>
<body bgcolor="darkorange" marginheight="0" marginwidth="0" topmargin="0" leftmargin="0">
<%=dateStr%><br>
<%
        if ( v_disp == null || v_disp.equals("") || v_disp.equals("null") )
        {
%>
<table width="100%" height="100%">
  <tr><td align="middle"<H1>WAS check OK!</H1></td></tr>
</table>
<%
        }
        else if ( v_disp.equals("simple") ) out.println(sb.toString());
        else out.println("<pre>" + sb.toString() + "</pre>");
%>
</body>
