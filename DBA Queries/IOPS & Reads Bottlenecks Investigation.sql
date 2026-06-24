/****************************************************************************
	IOPS & Reads Bottlenecks Investigation
****************************************************************************/

--Show me each mdf / ldf file and their LatencyAssessent
	SELECT   LEFT(mf.physical_name,100),   
	ReadLatency = CASE WHEN num_of_reads = 0 THEN 0 ELSE (io_stall_read_ms / num_of_reads) END, 
	WriteLatency = CASE WHEN num_of_writes = 0 THEN 0 ELSE (io_stall_write_ms / num_of_writes) END, 
	AvgLatency =  CASE WHEN (num_of_reads = 0 AND num_of_writes = 0) THEN 0 
				ELSE (io_stall / (num_of_reads + num_of_writes)) END,
	LatencyAssessment = CASE WHEN (num_of_reads = 0 AND num_of_writes = 0) THEN 'No data' ELSE 
		CASE WHEN (io_stall / (num_of_reads + num_of_writes)) < 2 THEN 'Excellent'
			WHEN (io_stall / (num_of_reads + num_of_writes)) BETWEEN 2 AND 5 THEN 'Very good' 
			WHEN (io_stall / (num_of_reads + num_of_writes)) BETWEEN 6 AND 15 THEN 'Good' 
			WHEN (io_stall / (num_of_reads + num_of_writes)) BETWEEN 16 AND 100 THEN 'Poor' 
			WHEN (io_stall / (num_of_reads + num_of_writes)) BETWEEN 100 AND 500 THEN  'Bad' 
			ELSE 'Deplorable' END  END, 
	[Avg KBs/Transfer] =  CASE WHEN (num_of_reads = 0 AND num_of_writes = 0) THEN 0 
			ELSE ((([num_of_bytes_read] + [num_of_bytes_written]) / (num_of_reads + num_of_writes)) / 1024) END, 
	LEFT (mf.physical_name, 2) AS Volume, 
	LEFT(DB_NAME (vfs.database_id),32) AS [Database Name]
	FROM sys.dm_io_virtual_file_stats (NULL,NULL) AS vfs  
	JOIN sys.master_files AS mf ON vfs.database_id = mf.database_id 
	AND vfs.file_id = mf.file_id 
	ORDER BY AvgLatency DESC

	--Which SPs are causing the issue - ordered by logica reads
	SELECT  DB_NAME(st.dbid) AS database_name,
	s.name AS schema_name,
	o.name AS object_name,
	SUM(qs.total_logical_reads) AS total_logical_reads,
	SUM(qs.total_physical_reads) AS total_physical_reads,
	SUM(qs.execution_count) AS total_executions,
	SUM(qs.total_logical_reads + qs.total_physical_reads) AS total_reads,
	CAST(SUM(qs.total_logical_reads + qs.total_physical_reads) 
		/ NULLIF(SUM(qs.execution_count),0) AS BIGINT) AS avg_reads_per_exec,
	SUM(qs.total_worker_time) / 1000 AS total_cpu_ms,
	(SUM(qs.total_worker_time) / NULLIF(SUM(qs.execution_count),0)) / 1000 AS avg_cpu_ms_per_exec
	FROM sys.dm_exec_query_stats qs
	CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
	LEFT JOIN sys.objects o ON st.objectid = o.object_id
	LEFT JOIN sys.schemas s ON o.schema_id = s.schema_id
	WHERE o.type_desc = 'SQL_STORED_PROCEDURE'
	GROUP BY DB_NAME(st.dbid), s.name, o.name, o.type_desc
	ORDER BY SUM(qs.execution_count) DESC,  total_logical_reads DESC

	
	SELECT
    wt.session_id,
    wt.wait_type,
    wt.blocking_session_id,
    er.status,
    er.command,
    st.text AS sql_text,
    qp.query_plan,
    OBJECT_NAME(sp.object_id, qp.dbid) AS object_name
FROM sys.dm_os_waiting_tasks AS wt
JOIN sys.dm_exec_requests AS er
    ON wt.session_id = er.session_id
CROSS APPLY sys.dm_exec_sql_text(er.sql_handle) AS st
CROSS APPLY sys.dm_exec_query_plan(er.plan_handle) AS qp
LEFT JOIN sys.objects AS sp
    ON sp.object_id = qp.objectid  -- You may need to parse XML to get this
WHERE wt.session_id > 50;  -- exclude system sessions

--Top resource consuming queries by physical reads
SELECT TOP 20
    DB_NAME(st.dbid) AS database_name,
    OBJECT_NAME(st.objectid, st.dbid) AS stored_procedure,
    qs.execution_count,
    qs.total_physical_reads,
    qs.total_physical_reads / NULLIF(qs.execution_count, 0) AS avg_physical_reads,
    qs.total_logical_reads,
    qs.total_worker_time / 1000 AS total_cpu_ms,
    qs.total_elapsed_time / 1000 AS total_elapsed_ms,
    qs.last_execution_time,
    st.text AS query_text
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
WHERE st.dbid = DB_ID()  -- current database only
ORDER BY qs.total_physical_reads DESC;


--calculate the CPU usage by queries over a 5 sec interval (per database)
EXEC sp_MSforeachdb '
USE [?];

DECLARE @init_sum_cpu_time INT,
        @utilizedCpuCount INT;

-- get CPU count used by SQL Server
SELECT @utilizedCpuCount = COUNT(*)
FROM sys.dm_os_schedulers
WHERE status = ''VISIBLE ONLINE'';

-- calculate the CPU usage by queries over a 5 sec interval (per database)
SELECT @init_sum_cpu_time = ISNULL(SUM(r.cpu_time), 0)
FROM sys.dm_exec_requests r
WHERE r.database_id = DB_ID();

WAITFOR DELAY ''00:00:05'';

SELECT
    DB_NAME() AS DatabaseName,
    CONVERT(DECIMAL(5,2),
        ((ISNULL(SUM(r.cpu_time), 0) - @init_sum_cpu_time)
         / (@utilizedCpuCount * 5000.00)) * 100
    ) AS [CPU from Queries as Percent of Total CPU Capacity]
FROM sys.dm_exec_requests r
WHERE r.database_id = DB_ID();
';



--calculate the CPU usage by queries over a 5 sec interval (per database)
EXEC sp_MSforeachdb '
USE [?];


SELECT TOP (20)
	DB_NAME(),
    qs.total_worker_time / 1000 AS total_cpu_ms,
    qs.execution_count,
    qs.total_worker_time / qs.execution_count / 1000 AS avg_cpu_ms,
    SUBSTRING(t.text,
        qs.statement_start_offset / 2,
        (CASE WHEN qs.statement_end_offset = -1
              THEN LEN(t.text)
              ELSE qs.statement_end_offset END
         - qs.statement_start_offset) / 2) AS query_text
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) t
ORDER BY qs.total_worker_time DESC;

';



--blocked transactions excluding your own session
SELECT TOP 50
    r.session_id,
    s.login_name,
    s.host_name,
    s.program_name,
    r.status,
    r.cpu_time,
    r.total_elapsed_time,
    r.reads,
    r.writes,
    r.wait_type,
    r.wait_time,
    r.blocking_session_id,
    DB_NAME(r.database_id) AS database_name,
    OBJECT_NAME(t.objectid, t.dbid) AS proc_name,
    SUBSTRING(t.text, r.statement_start_offset/2 + 1,
        CASE 
            WHEN r.statement_end_offset = -1 THEN LEN(CONVERT(nvarchar(max), t.text))
            ELSE (r.statement_end_offset - r.statement_start_offset)/2 + 1
        END) AS running_statement,
    t.text AS batch_text
FROM sys.dm_exec_requests r
JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE r.database_id = DB_ID('HRS.MSiteMicro.Report')
  AND r.session_id <> @@SPID 
  AND s.is_user_process = 1  
  AND r.total_elapsed_time > 10000
ORDER BY r.total_elapsed_time DESC;