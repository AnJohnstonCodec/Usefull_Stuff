/********************************************************************
		Udemy: Performance tuning queries
********************************************************************/

--Gives generic info on how much space used in a DB
SP_SPACEUSED

/********************************************************************
		Indexes / Fragmentation
********************************************************************/

--Info on space used per table and index
SELECT S.[Name] AS SchemaName, T.[name] AS TableName, P.Rows AS RowCounts
, SUM(A.total_pages) * 8 AS TotalSpaceKB
, SUM(A.used_pages) * 8 AS UsedSpaceKB
, (SUM(A.total_pages) - SUM (A.used_pages)) * 8 AS UnusedSpaceKB
, I.type_desc AS IndexType, I.name AS IndexName
FROM sys.tables T 
INNER JOIN sys.schemas S ON S.schema_id = T.schema_id
INNER JOIN sys.indexes I ON T.object_id = I.object_id
INNER JOIN sys.partitions P ON P.object_id = I.object_id 
							AND I.index_id = P.index_id
INNER JOIN sys.allocation_units A ON P.partition_id = A.container_id
WHERE (T.Name NOT LIKE 'dt%')
AND (T.is_ms_shipped = 0) AND (I.object_id > 255)
--AND T.name = 'AC_FatigueRecords' --TableName
GROUP BY T.Name, S.name, P.rows, I.type_desc, I.name 
ORDER BY SchemaName, TableName

--Determine fragmentation
SELECT DB_NAME(DATABASE_ID) AS [Database Name]
	, OBJECT_NAME(OBJECT_ID) AS [Table Name]
	, SI.name AS [Index Name], index_type_desc AS [Index Type]
	, avg_fragmentation_in_percent AS [Avg Page Frag]
	, page_count AS [Page Counts]
FROM sys.dm_db_index_physical_stats (DB_ID(), NULL, NULL, NULL, N'LIMITED') DPS
JOIN sysindexes SI ON DPS.OBJECT_ID = SI.ID AND DPS.Index_ID = SI.indid
ORDER BY avg_fragmentation_in_percent  DESC

--Solution to index Fragmentation
/*
Reorganise if index fragmentation ranges between 5 to 30 %
Rebuild if greater than 30%	*/
ALTER INDEX 
[IX_EmployeeShift_LogoutTimeUTC_EmployeeGroupID_LoginTimeUTC] 
ON employee_shift REORGANIZE 

ALTER INDEX 
[IX_EmployeeShift_LogoutTimeUTC_EmployeeGroupID_LoginTimeUTC] 
ON employee_shift REBUILD WITH (FILLFACTOR = 90, ONLINE = ON) ;

--Use when you need to troubleshoot statistics. 
--	DBCC SHOW_STATISTICS ('TableName'					,	  IndexName)
	DBCC SHOW_STATISTICS ('AttendanceCore.AC_FatigueRecords', [idx_AC_FatigueRecords_StartEmployeeTransactionID])


--To view what is currently in the cache
SELECT CP.plan_handle, ST.text, CP.cacheobjtype, CP.objtype, CP.size_in_bytes
FROM sys.dm_exec_cached_plans CP
CROSS APPLY sys.dm_exec_sql_text (plan_handle) AS ST

/*You would not want to run DBCC FREPROCCACHE in production as it would wipe out the entire cache
Run the following command to get a specific plan handle
*/
SELECT CP.plan_handle, ST.text, CP.cacheobjtype
FROM sys.dm_exec_cached_plans CP
CROSS APPLY sys.dm_exec_sql_text (plan_handle) AS ST
WHERE ST.Text LIKE '%CSELECT   *   FROM OpenRowset(TABLE XTP_MM_CONSUMER)%'

DBCC FREPROCCACHE (0x06003000BBDE3F03105FD7A8A601000001000000000000000000000000000000000000000000000000000000)


/********************************************************************
	Locking

	Resource type: Displays a resource where the locks are being acquired
	ALLOCATION_UNIT,  APPLICATION, DATABASE, EXTENT, FILE, HOBT, METADATA, OBJECT, PAGE, KEY, RID.
********************************************************************/

SELECT resource_type, request_mode, resource_description
FROM sys.dm_tran_locks


