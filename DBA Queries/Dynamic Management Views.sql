/**********************Dynamic Management Views************************/
/*
	DMOs or Dynamic Management objects follow a naming convention:
	sys.dm_exec_*	Conections, sessions, requests and every execution
	sys.dm_os_*		Info for the operating system on which SQL Server runs
	sys.dm_tran_*	Details on transactions
	sys.dm_io_*		IO Processes
	sys.dm_db_*		Database scoped info

	SQL Server retains the info accessible through DMOs in memory
	Info will be reset if SQL Server restarts.
**********************************************************************/


exec msdb.dbo.sp_help_jobhistory

@job_id = '<JobUniqueidentifier>',

@mode='FULL' 

--What are the most common types of waits
--Wait types to watch out for:
--WRITELOG: when a thread is waiting for a log block to be written to disk by an asynchronous I/O. 
--PAGEIOLATCH_SH: When a thread is waiting for the read of a data file page from disk to complete
--CXPACKET: Class Exchange Packet data rows exchanged among two parallel threads that are the part of a single process
--Hint: if CXPACKET is less than 50% of total waits, it shouldn’t be considered as a problem but rather as an indicator
SELECT * FROM  sys.dm_os_wait_stats
ORDER BY wait_time_ms DESC

--How many tasks are runnable
SELECT runnable_tasks_count,  * FROM sys.dm_os_schedulers 


Select Session_id, request_time, requested_memory_kb, grant_time, granted_memory_kb, used_memory_kb
, query_cost, wait_time_ms
FROM sys.dm_exec_query_memory_grants;

--You need to join it to another table (dm_exec_query_memory_grants) to get the sql_handle (or plan_handle).
Select * FROM sys.dm_exec_sql_text --errors as is expecting (parameter)

Select * FROM sys.dm_exec_sql_plan

SELECT t.*
FROM sys.dm_exec_requests AS r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) AS t


--If any of these counters too high Tune DB performance adding indexes
--Normalise / partition tables
SELECT * FROM sys.dm_os_performance_counters
WHERE counter_name IN ('Page lookups/sec','Page reads/sec','Page writes/sec')



--The following DMVs are for understanding memory usage on server
--Current state of the cache
SELECT * FROM sys.dm_os_memory_cache_counters

--Resource usage info (total physical memory available and High / low memory state
SELECT * FROM sys.dm_os_sys_memory

--info on memory clerk processes
SELECT * FROM sys.dm_os_memory_clerks

--Detect CPU pressure (Schedulers Vs Workers Vs Tasks)
--A scheduler can be described as a piece of software that coordinates the execution of different processes and administers its available resources
--Workers are the processes kicked off by the scheduler
--A task is a piece of work
Select * FROM sys.dm_os_schedulers  

--Show all extended events (1932 in total)
SELECT
    obj.object_type,
    pkg.name AS [package_name],
    obj.name AS [object_name],
    obj.description AS [description]
FROM sys.dm_xe_objects  AS obj
    INNER JOIN sys.dm_xe_packages AS pkg  ON pkg.guid = obj.package_guid
WHERE obj.object_type in ('action',  'event',  'target')
ORDER BY obj.object_type,
    pkg.name,
    obj.name;


--Create Extended Events Session via SQL 
IF EXISTS (SELECT * FROM sys.server_event_sessions WHERE name='test_session')
    DROP EVENT session test_session ON SERVER;
GO
CREATE EVENT SESSION test_session
ON SERVER
    ADD EVENT sqlos.async_io_requested,
    ADD EVENT sqlserver.lock_acquired
    ADD TARGET package0.etw_classic_sync_target (SET default_etw_session_logfile_path = N'C:\demo\traces\sqletw.etl' )
    WITH (MAX_MEMORY=4MB, MAX_EVENT_SIZE=4MB);
GO


--Cross Apply Several DMVs together for more usful results
SELECT *  
FROM Sys.dm_exec_cached_plans AS CP
CROSS APPLY Sys.dm_exec_sql_text(Plan_handle) AS ST
CROSS APPLY Sys.dm_exec_query_plan_stats(plan_handle) AS QPS


--Which queries use the most cumulative CPU
SELECT CPU.plan_handle, CPU.total_worker_time
, Q.dbid, Q.objectid, Q.number, Q.encrypted, Q.text
FROM (	SELECT TOP 50 QS.plan_handle, QS.total_worker_time
		FROM sys.dm_exec_query_stats QS
		ORDER BY QS.total_worker_time DESC) AS CPU
CROSS APPLY sys.dm_exec_sql_text(plan_handle) AS Q
ORDER BY CPU.total_worker_time DESC



--A more advanced use of the above DMV applied to other DMVs to produce a better result set is the following query:
--Note at the bottom that it orders by a calculated function I.E. ordered by most beneficial. 
SELECT  CONVERT(VARCHAR, GETDATE(), 126) AS Runtime
	, MIG.index_group_handle, MID.Index_handle
	, CONVERT (DECIMAL (28, 1), MIGS.avg_total_user_cost * MIGS.avg_user_impact * 
	(MIGS.user_seeks + MIGS.user_scans)) AS [Improvement Measure]
	, 'CREATE INDEX missing_index_' + CONVERT (VARCHAR, MIG.index_group_handle) + ' ' + 
	CONVERT(VARCHAR, MID.index_handle) + ' ON ' + MID.statement + '
	(' + ISNULL (MID.Equality_columns, '') 
	+ CASE WHEN MID.equality_columns IS NOT NULL
	AND MID.inequality_columns IS NOT NULL
	THEN  ',' ELSE '' END + ISNULL (MID.inequality_columns, '') + ')'
	+ ISNULL (' INCLUDE (' + MID.included_columns + ')', '') AS [create index statement]
	, MIGS.*
	, MID.database_id
	, MID.object_id
FROM sys.dm_db_missing_index_groups as MIG
INNER JOIN sys.dm_db_missing_index_group_stats AS MIGS ON MIGS.Group_handle = MIG.index_group_handle
INNER JOIN sys.dm_db_missing_index_details  AS MID ON MIG.index_handle = mid.index_handle
ORDER BY MIGS.avg_total_user_cost * MIGS.avg_user_impact * (MIGS.user_seeks + MIGS.user_scans) DESC


--Query Text and Wait types
SELECT r.[session_id]
, r.[database_id]
, Db_name(r.[database_id])
, r.[command]
, r.[status]
, t.[text]
, qp.[query_plan]
, mg.[requested_memory_kb]
, mg.[granted_memory_kb]
, mg.[max_used_memory_kb]
, r.[session_id]
, r.[blocking_session_id]
, r.[wait_resource]
, r.[wait_type]
, r.[wait_time]
, r.[last_wait_type]
FROM sys.dm_exec_requests r
left join sys.dm_exec_query_memory_grants mg on mg.[session_id] = r.session_id
outer APPLY sys.dm_exec_sql_text(r.sql_handle) AS t
outer apply sys.dm_exec_query_plan(r.plan_handle) as qp
where r.[database_id] > 5



--Most expensive queries on the instance DB. 
SELECT TOP 5 query_stats.query_hash AS "Query Hash",
SUM(query_stats.total_worker_time) / SUM (query_stats.execution_count) AS "Avg CPU Time",
MIN(query_stats.statement_text) AS "Statement Text"
FROM 
	(SELECT QS.*,
		SUBSTRING(ST.text, (QS.statement_start_offset/2) + 1,
			((CASE statement_start_offset
				WHEN -1 THEN DATALENGTH(ST.text)
				ELSE QS.statement_end_offset END
			- QS.statement_start_offset)/2) +1) AS statement_text
FROM sys.dm_exec_query_stats AS QS
CROSS APPLY sys.dm_exec_sql_text (QS.sql_handle) AS ST) as query_stats
--WHERE DBName = @DBName 
GROUP BY query_stats.query_hash
ORDER BY 2 DESC;


SELECT * 
FROM LabourHoursCore.LHC_LabourHoursActual A
CROSS APPLY LabourHoursCore.LHC_LabourHoursActual B
CROSS APPLY LabourHoursCore.LHC_LabourHoursActual C
