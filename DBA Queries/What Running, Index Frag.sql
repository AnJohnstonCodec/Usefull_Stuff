
--Percent complete 
SELECT command, percent_complete, start_time 
FROM sys.dm_exec_requests 
WHERE session_id = 54
GO


SELECT r.[session_id], r.[database_id], Db_name(r.[database_id]), r.[command], r.[status], t.[text], qp.[query_plan], mg.[requested_memory_kb], mg.[granted_memory_kb], mg.[max_used_memory_kb], r.[session_id], r.[blocking_session_id], r.[wait_resource], r.[wait_type], r.[wait_time], r.[last_wait_type]
FROM sys.dm_exec_requests r
left join sys.dm_exec_query_memory_grants mg on mg.[session_id] = r.session_id
outer APPLY sys.dm_exec_sql_text(r.sql_handle) AS t
outer apply sys.dm_exec_query_plan(r.plan_handle) as qp
where r.[database_id] > 5


--CPU FROM queries as % of total CPU Capacity
DECLARE @init_sum_cpu_time int,
        @utilizedCpuCount int 
--get CPU count used by SQL Server
SELECT @utilizedCpuCount = COUNT( * )
FROM sys.dm_os_schedulers
WHERE status = 'VISIBLE ONLINE' 
--calculate the CPU usage by queries OVER a 5 sec interval 
SELECT @init_sum_cpu_time = SUM(cpu_time) FROM sys.dm_exec_requests
WAITFOR DELAY '00:00:05'
SELECT CONVERT(DECIMAL(5,2), ((SUM(cpu_time) - @init_sum_cpu_time) / (@utilizedCpuCount * 5000.00)) * 100) AS [CPU from Queries as Percent of Total CPU Capacity] 
FROM sys.dm_exec_requests

ALTER INDEX indexName ON mySchema.myTable REORGANIZE


--What has recently completed and how long did it take
SELECT * FROm [_Maintenance].TraceInfo.EE_rpc_completed
Order by EE_LogDate DESC

SELECT * FROm [_Maintenance].TraceInfo.EE_rpc_completed
WHERE ee_OBJECTNAME = 'spCourses_SyncIds'
AND  EE_DatabaseName = 'BalfourBeattyMSite'
Order by EE_LogDate DESC


--What's Currently Running
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

SELECT
	(
		SELECT
			text
		FROM sys.dm_exec_sql_text(sql_handle)
	) AS SQL_Object,
	cpu_time AS cpu_time_in_ms,
	total_elapsed_time AS total_elapsed_time_in_ms,
	DB_NAME(database_id) AS database_name,
	last_wait_type,
	wait_time,
	database_id,
	session_id,
	blocking_session_id,
	wait_resource,
	[sql_handle],
	--The below can get blocked in certain circumstances. Comment it out if blocked.
	/*(
		select query_plan from sys.dm_exec_query_plan(plan_handle)
	) AS SQL_Plan,*/
	*
	FROM master.sys.dm_exec_requests AS DER WITH(NOLOCK)
	WHERE
		sql_handle IS NOT NULL
		AND
		@@SPID <> session_id
		AND
		DB_NAME(database_id) <> 'master'
		/*AND
		DB_NAME(database_id) = 'BalfourBeattyMSite'*/
	order by cpu_time_in_ms desc
	--ORDER BY total_elapsed_time_in_ms DESC
	--ORDER BY DER.session_id


	KIll 130
	
SELECT Object_name(t.object_id) [table],
       s.NAME AS SchemaName,
       IU.index_id,
	   i.name AS IndexName,
	   user_seeks, user_scans, user_lookups,
       user_updates, system_seeks, system_scans,
       system_lookups, last_user_seek,
       last_user_scan, last_user_lookup, last_user_update
FROM sys.dm_db_index_usage_stats  IU
INNER JOIN sys.tables T on T.object_id = IU.object_id
INNER JOIN sys.schemas S on T.schema_id = S.schema_id
INNER JOIN sys.indexes I ON I.object_id = IU.object_id
AND IU.index_id = I.index_id
WHERE I.Name = 'IX_employee_custom_fields_string_data'

/*
DM Exec requests Can be joined to memory grants to show you what’s been granted 
(use to see how much memory a query consumes) 
This is how much memory a session is using. Shows excessive grants.*/

SELECT r.[session_id], r.[database_id], Db_name(r.[database_id]), r.[command], r.[status], t.[text], qp.[query_plan], mg.[requested_memory_kb], mg.[granted_memory_kb], mg.[max_used_memory_kb], r.[session_id], r.[blocking_session_id], r.[wait_resource], r.[wait_type], r.[wait_time], r.[last_wait_type]
FROM sys.dm_exec_requests r
left join sys.dm_exec_query_memory_grants mg on mg.[session_id] = r.session_id
outer APPLY sys.dm_exec_sql_text(r.sql_handle) AS t
outer apply sys.dm_exec_query_plan(r.plan_handle) as qp
where r.[database_id] > 5



SELECT * 
FROm dbo.ClientHostPrefix CH
JOIN dbo.Client  C ON CH.ClientId = C.Id



SELECT TOP 1000  Source, Message, User AS Username, StatusCode, TimeUtc, AllXml
FROM [Elmah].[ELMAH_Error]
WHERE CAST(TIMEUTC AS Date) = CAST(GETDATE() AS DATE)
ORder by TimeUtc DESC

USe HillGroupMSite
--Show index fragmentation
SELECT S.name as 'Schema',
T.name as 'Table',
I.name as 'Index',
DDIPS.avg_fragmentation_in_percent,
DDIPS.page_count
FROM sys.dm_db_index_physical_stats (DB_ID(), NULL, NULL, NULL, NULL) AS DDIPS
INNER JOIN sys.tables T on T.object_id = DDIPS.object_id
INNER JOIN sys.schemas S on T.schema_id = S.schema_id
INNER JOIN sys.indexes I ON I.object_id = DDIPS.object_id
AND DDIPS.index_id = I.index_id
WHERE DDIPS.database_id = DB_ID()
and I.name is not null
AND DDIPS.avg_fragmentation_in_percent > 0
ORDER BY DDIPS.avg_fragmentation_in_percent desc



EXEC sp_MSforeachdb '
USE [?]
IF EXISTS (
    SELECT 1
    FROM [?].sys.tables t
    JOIN [?].sys.schemas s ON t.schema_id = s.schema_id
    WHERE t.name = ''ELMAH_Error''
      AND s.name = ''Elmah''
)
IF EXISTS
    (
        SELECT 1
        FROM [Elmah].[ELMAH_Error]
        WHERE TimeUtc >= CONVERT(date, GETDATE())
          AND TimeUtc < DATEADD(day, 1, CONVERT(date, GETDATE()))
    )
BEGIN
    SELECT 
        COUNT(*) AS ElmahCount,
        ''?'' AS [Database]
    FROM [?].[Elmah].[ELMAH_Error]
    WHERE CAST(TimeUtc AS date) = CAST(GETDATE() AS date) 
END
';


Use VinciMSite


SELECT top 1000 * FROM Elmah.ELMAH_Error 
WHERE CAST(TimeUtc AS date) = CAST(GETDATE() AS date)
order by TimeUtc DESC


/************************************************************************
	Blocking transactions
************************************************************************/

WITH cteBL (session_id, blocking_these) AS 
(SELECT s.session_id, blocking_these = x.blocking_these FROM sys.dm_exec_sessions s 
CROSS APPLY    (SELECT isnull(convert(varchar(6), er.session_id),'') + ', '  
                FROM sys.dm_exec_requests as er
                WHERE er.blocking_session_id = isnull(s.session_id ,0)
                AND er.blocking_session_id <> 0
                FOR XML PATH('') ) AS x (blocking_these)
)
SELECT s.session_id, blocked_by = r.blocking_session_id, bl.blocking_these
, batch_text = t.text, input_buffer = ib.event_info, * 
FROM sys.dm_exec_sessions s 
LEFT OUTER JOIN sys.dm_exec_requests r on r.session_id = s.session_id
INNER JOIN cteBL as bl on s.session_id = bl.session_id
OUTER APPLY sys.dm_exec_sql_text (r.sql_handle) t
OUTER APPLY sys.dm_exec_input_buffer(s.session_id, NULL) AS ib
WHERE blocking_these is not null or r.blocking_session_id > 0
ORDER BY len(bl.blocking_these) desc, r.blocking_session_id desc, r.session_id;



WITH cteHead ( session_id,request_id,wait_type,wait_resource,last_wait_type,is_user_process,request_cpu_time
,request_logical_reads,request_reads,request_writes,wait_time,blocking_session_id,memory_usage
,session_cpu_time,session_reads,session_writes,session_logical_reads
,percent_complete,est_completion_time,request_start_time,request_status,command
,plan_handle,sql_handle,statement_start_offset,statement_end_offset,most_recent_sql_handle
,session_status,group_id,query_hash,query_plan_hash) 
AS ( SELECT sess.session_id, req.request_id, LEFT (ISNULL (req.wait_type, ''), 50) AS 'wait_type'
    , LEFT (ISNULL (req.wait_resource, ''), 40) AS 'wait_resource', LEFT (req.last_wait_type, 50) AS 'last_wait_type'
    , sess.is_user_process, req.cpu_time AS 'request_cpu_time', req.logical_reads AS 'request_logical_reads'
    , req.reads AS 'request_reads', req.writes AS 'request_writes', req.wait_time, req.blocking_session_id,sess.memory_usage
    , sess.cpu_time AS 'session_cpu_time', sess.reads AS 'session_reads', sess.writes AS 'session_writes', sess.logical_reads AS 'session_logical_reads'
    , CONVERT (decimal(5,2), req.percent_complete) AS 'percent_complete', req.estimated_completion_time AS 'est_completion_time'
    , req.start_time AS 'request_start_time', LEFT (req.status, 15) AS 'request_status', req.command
    , req.plan_handle, req.[sql_handle], req.statement_start_offset, req.statement_end_offset, conn.most_recent_sql_handle
    , LEFT (sess.status, 15) AS 'session_status', sess.group_id, req.query_hash, req.query_plan_hash
    FROM sys.dm_exec_sessions AS sess
    LEFT OUTER JOIN sys.dm_exec_requests AS req ON sess.session_id = req.session_id
    LEFT OUTER JOIN sys.dm_exec_connections AS conn on conn.session_id = sess.session_id 
    )
, cteBlockingHierarchy (head_blocker_session_id, session_id, blocking_session_id, wait_type, wait_duration_ms,
wait_resource, statement_start_offset, statement_end_offset, plan_handle, sql_handle, most_recent_sql_handle, [Level])
AS ( SELECT head.session_id AS head_blocker_session_id, head.session_id AS session_id, head.blocking_session_id
    , head.wait_type, head.wait_time, head.wait_resource, head.statement_start_offset, head.statement_end_offset
    , head.plan_handle, head.sql_handle, head.most_recent_sql_handle, 0 AS [Level]
    FROM cteHead AS head
    WHERE (head.blocking_session_id IS NULL OR head.blocking_session_id = 0)
    AND head.session_id IN (SELECT DISTINCT blocking_session_id FROM cteHead WHERE blocking_session_id != 0)
    UNION ALL
    SELECT h.head_blocker_session_id, blocked.session_id, blocked.blocking_session_id, blocked.wait_type,
    blocked.wait_time, blocked.wait_resource, h.statement_start_offset, h.statement_end_offset,
    h.plan_handle, h.sql_handle, h.most_recent_sql_handle, [Level] + 1
    FROM cteHead AS blocked
    INNER JOIN cteBlockingHierarchy AS h ON h.session_id = blocked.blocking_session_id and h.session_id!=blocked.session_id --avoid infinite recursion for latch type of blocking
    WHERE h.wait_type COLLATE Latin1_General_BIN NOT IN ('EXCHANGE', 'CXPACKET') or h.wait_type is null
    )
SELECT bh.*, txt.text AS blocker_query_or_most_recent_query 
FROM cteBlockingHierarchy AS bh 
OUTER APPLY sys.dm_exec_sql_text (ISNULL ([sql_handle], most_recent_sql_handle)) AS txt;


-- See who is blocking whom
SELECT
    DB_NAME(r.database_id) AS [DatabaseName],
    r.session_id AS [BlockedSession],
    r.status,
    r.wait_type,
    r.wait_time,
    r.blocking_session_id AS [BlockingSession],
    t.text AS [SQLText]
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
--WHERE r.blocking_session_id <> 0
ORDER BY [DatabaseName], [BlockedSession];

-- Details on the blocking session
SELECT 
    s.session_id,
    s.login_name,
    s.host_name,
    s.program_name,
    s.status,
    r.command,
    t.text AS [SQLText]
FROM sys.dm_exec_sessions s
JOIN sys.dm_exec_requests r ON s.session_id = r.session_id
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE s.session_id IN ( 137);
--Use wait resource for the following query - first 3 numbers
SELECT file_id, name, physical_name 
FROM sys.master_files 
WHERE database_id = 383;

DBCC TRACEON(3604);
DBCC PAGE (383, 1, 25172712, 3);

EXEC sp_who2;

SELECT 
    (cntr_value/1024) AS BufferPoolMB
FROM sys.dm_os_performance_counters
WHERE counter_name = 'Database Pages';

--Search for text inside SQL Server Agent jobs
SELECT j.name AS job_name, s.step_id, s.step_name
FROM msdb.dbo.sysjobsteps s
JOIN msdb.dbo.sysjobs j ON j.job_id = s.job_id
WHERE s.command LIKE '%sp_stop_job%'
   OR s.command LIKE '%stop_job%';


/* Logging micro query */
select *
from LogCore.LC_LogEntriesError e
join LogCore.LC_LogMicroService ms on e.MicroServiceId = ms.LogMicroServiceId
 and ms.Name like '%dashboard%'
 order by e.LogId desc


 IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = N'CaptureSPs')
    DROP EVENT SESSION [CaptureSPs] ON SERVER;
GO

CREATE EVENT SESSION [CaptureSchemaProcs] ON SERVER
ADD EVENT sqlserver.rpc_completed
(
    ACTION
    (
        sqlserver.client_app_name,
        sqlserver.client_hostname,
        sqlserver.database_name,
        sqlserver.username,
        sqlserver.session_id
    )
    WHERE ( sqlserver.database_name = N'HRS.MSiteMicro.Report'  AND sqlserver.is_system = 0
    )
)
ADD TARGET package0.ring_buffer;
GO
ALTER EVENT SESSION [CaptureSPs] ON SERVER STATE = START;
GO