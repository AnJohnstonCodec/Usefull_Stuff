/******************************************************************************
*********************************dba queries **********************************
*******************************************************************************/
DBCC SQLPERF (LOGSPACE)

EXEC sp_spaceused snowmirror_backup_118


sp_testlinkedserver N'UKSECSM01\SNOWBI'

GO

EXEC sp_readerrorlog

--Select from transaction log
Select * from fn_dblog (null,null)

--Check values for NVARCHAR fields for TRADE
--Lookup value called trade to get values
--Find me all cols which contain "%Search Word%"
SELECT schema_name(tab.schema_id) as schema_name,
    tab.name as table_name, 
	col.name as column_name,
    col.column_id,
    t.name as data_type,    
    col.max_length,col.precision
FROM sys.tables as tab
    INNER JOIN sys.columns as col
        on tab.object_id = col.object_id
    LEFT JOIN sys.types as t
    on col.user_type_id = t.user_type_id
WHERE col.name LIKE '%Decommissionedom%'
ORDER BY tab.name

--Find value in columns accreditation_group, accreditation_group_trade
DECLARE @TableName nvarchar(256) = 'accreditation_group_trade';
DECLARE @Find nvarchar(50) = '%Anthony%';
DECLARE @sql nvarchar(max) = '';
SELECT @sql = @sql +
    CASE 
        WHEN @sql = '' THEN ''
        ELSE ' OR '
    END + '[' + cols.COLUMN_NAME +']' + ' LIKE ''%' + @Find +'%'''
FROM INFORMATION_SCHEMA.COLUMNS cols
--WHERE cols.TABLE_NAME = @TableName
select @sql = 'SELECT * FROM ' + @TableName + ' WHERE ' + @sql 
execute(@sql)


------- Find Table in any database on instance ------------
GO
declare @sql nvarchar(max);
select @sql = 
    (select ' UNION ALL
        SELECT ' +  + quotename(name,'''') + ' as database_name,
               s.name COLLATE DATABASE_DEFAULT
                    AS schema_name,
               t.name COLLATE DATABASE_DEFAULT as table_name 
               FROM '+ quotename(name) + '.sys.tables t
               JOIN '+ quotename(name) + '.sys.schemas s
                    on s.schema_id = t.schema_id
				WHERE t.name like ''%Transaction%'''
    from sys.databases 
    where state=0
    order by [name] for xml path(''), type).value('.', 'nvarchar(max)');
set @sql = stuff(@sql, 1, 12, '') + ' order by database_name, 
                                               schema_name,
                                               table_name';
execute (@sql);

------- Find Column in any database on instance ------------
GO
declare @sql nvarchar(max);
select @sql = 
    (select ' UNION ALL
        SELECT ' +  + quotename(name,'''') + ' as database_name,
				c.name COLLATE DATABASE_DEFAULT as column_name,
				s.name COLLATE DATABASE_DEFAULT
                    AS schema_name,
				t.name COLLATE DATABASE_DEFAULT as table_name				
				FROM '+ quotename(name) + '.sys.tables t
				JOIN '+ quotename(name) + '.sys.schemas s on s.schema_id = t.schema_id
				JOIN '+ quotename(name) + '.sys.columns  c on c.object_id = t.object_id
				WHERE C.name like ''%Created%'''
    from sys.databases 
    where state=0
    order by [name] for xml path(''), type).value('.', 'nvarchar(max)');
set @sql = stuff(@sql, 1, 12, '') + ' order by database_name, 
                                               schema_name,
                                               table_name';
execute (@sql);


--------------------------------------------------------
--Find value in All columns, All tables in a database
DROP TABLE IF EXISTS #Results
DECLARE @SearchStr nvarchar(100)
SET @SearchStr = '%Delivery%'
CREATE TABLE #Results (ColumnName nvarchar(370), ColumnValue nvarchar(3630))
SET NOCOUNT ON
DECLARE @TableName nvarchar(256), @ColumnName nvarchar(128), @SearchStr2 nvarchar(110)
SET  @TableName = ''
SET @SearchStr2 = QUOTENAME('%' + @SearchStr + '%','''')
 
WHILE @TableName IS NOT NULL
 
BEGIN
    SET @ColumnName = ''
    SET @TableName = 
    (
        SELECT MIN(QUOTENAME(TABLE_SCHEMA) + '.' + QUOTENAME(TABLE_NAME))
        FROM     INFORMATION_SCHEMA.TABLES
        WHERE         TABLE_TYPE = 'BASE TABLE'
            AND    QUOTENAME(TABLE_SCHEMA) + '.' + QUOTENAME(TABLE_NAME) > @TableName
            AND    OBJECTPROPERTY(
                    OBJECT_ID(
                        QUOTENAME(TABLE_SCHEMA) + '.' + QUOTENAME(TABLE_NAME)
                         ), 'IsMSShipped'
                           ) = 0
    )
 
    WHILE (@TableName IS NOT NULL) AND (@ColumnName IS NOT NULL)
         
    BEGIN
        SET @ColumnName =
        (
            SELECT MIN(QUOTENAME(COLUMN_NAME))
            FROM     INFORMATION_SCHEMA.COLUMNS
            WHERE         TABLE_SCHEMA    = PARSENAME(@TableName, 2)
                AND    TABLE_NAME    = PARSENAME(@TableName, 1)
                AND    DATA_TYPE IN ('char', 'varchar', 'nchar', 'nvarchar', 'int', 'decimal')
                AND    QUOTENAME(COLUMN_NAME) > @ColumnName
        )
 
        IF @ColumnName IS NOT NULL
         
        BEGIN
            INSERT INTO #Results
            EXEC
            (
                'SELECT ''' + @TableName + '.' + @ColumnName + ''', LEFT(' + @ColumnName + ', 3630) FROM ' + @TableName + ' (NOLOCK) ' +
                ' WHERE ' + @ColumnName + ' LIKE ' + @SearchStr2
            )
        END
    END   
END
SELECT ColumnName, ColumnValue FROM #Results
DROP TABLE #Results

--Find me object where name like
SELECT name AS [Name], 
       SCHEMA_NAME(schema_id) AS schema_name, 
       type_desc, 
       create_date, 
       modify_date
FROM sys.objects
WHERE type ='u'
AND name LIKE '%Decommissioned%'


--Find Database on server
SELECT Name FROM sys.databases
WHERE Name Like '%Global%'

--List all User Defined Types and each column inside them with data types
  SELECT
    tt.name AS table_type_name,
    c.name AS column_name,
    c.column_id,
    t.name AS type_name,
    c.max_length,
    c.precision,
    c.scale,
    c.collation_name,
    c.is_nullable
FROM 
    sys.columns As c
    JOIN sys.table_types AS tt
        ON c.object_id = tt.type_table_object_id
    JOIN sys.types AS t
        ON t.user_type_id = c.user_type_id
WHERE TT.name = 'EmployeeAccreditation'
ORDER BY
    tt.name,
    c.column_id


--List all schemas 
SELECT name FROM sys.schemas
SELECT SCHEMA_NAME FROM INFORMATION_SCHEMA.SCHEMATA

--Find PKs by table name.
SELECT COLUMN_NAME
FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE
WHERE OBJECTPROPERTY(OBJECT_ID(CONSTRAINT_SCHEMA + '.' + QUOTENAME(CONSTRAINT_NAME)), 'IsPrimaryKey') = 1
AND TABLE_NAME = 'Staged_Updates_access_event_transactions_event_types' AND TABLE_SCHEMA = 'dbo'

declare @query nvarchar(max);
set @query =
(select 'select ''' + name + ''' as database_name,
                name COLLATE DATABASE_DEFAULT as schema_name 
         from ['+ name + '].sys.schemas union all ' 
		 --where ['+ name + '] like ''%LHC%'' '
  from sys.databases 
  where database_id > 4
  for xml path(''), type).value('.', 'nvarchar(max)');
set @query = left(@query,len(@query)-10) + ' order by database_name, schema_name';
execute (@query);

--Find constraint by name
select schema_name(fk_tab.schema_id) + '.' + fk_tab.name as foreign_table,
    '>-' as rel,
    schema_name(pk_tab.schema_id) + '.' + pk_tab.name as primary_table,
    substring(column_names, 1, len(column_names)-1) as [fk_columns],
    fk.name as fk_constraint_name
from sys.foreign_keys fk
    inner join sys.tables fk_tab
        on fk_tab.object_id = fk.parent_object_id
    inner join sys.tables pk_tab
        on pk_tab.object_id = fk.referenced_object_id
    cross apply (select col.[name] + ', '
                    from sys.foreign_key_columns fk_c
                        inner join sys.columns col
                            on fk_c.parent_object_id = col.object_id
                            and fk_c.parent_column_id = col.column_id
                    where fk_c.parent_object_id = fk_tab.object_id
                      and fk_c.constraint_object_id = fk.object_id
                            order by col.column_id
                            for xml path ('') ) D (column_names)
order by schema_name(fk_tab.schema_id) + '.' + fk_tab.name,
    schema_name(pk_tab.schema_id) + '.' + pk_tab.name



--Find FK names and tables referencing a particular column
SELECT OBJECT_NAME(f.object_id) as ForeignKeyConstraintName,
    OBJECT_NAME(f.parent_object_id) TableName,
    COL_NAME(fk.parent_object_id,fk.parent_column_id) ColumnName,
    OBJECT_NAME(fk.referenced_object_id) as ReferencedTableName,
    COL_NAME(fk.referenced_object_id,fk.referenced_column_id) as ReferencedColumnName
FROM sys.foreign_keys AS f
    INNER JOIN sys.foreign_key_columns AS fk 
        ON f.OBJECT_ID = fk.constraint_object_id
    INNER JOIN sys.tables t
        ON fk.referenced_object_id = t.object_id

WHERE OBJECT_NAME(fk.referenced_object_id) = 'AC_FILO'
    and COL_NAME(fk.referenced_object_id,fk.referenced_column_id) = 'FILOID'

EXEC sp_help 'dbo.Employee'
GO

--Most useful info from dvm like who_2
Select total_elapsed_time, command, percent_complete, wait_time, wait_type,  [status]
FROM sys.dm_exec_requests

--Filtered sp_who2 query removing system processes
DECLARE @Table TABLE(
  SPID INT,
  Status VARCHAR(MAX),
  LOGIN VARCHAR(MAX),
  HostName VARCHAR(MAX),
  BlkBy VARCHAR(MAX),
  DBName VARCHAR(MAX),
  Command VARCHAR(MAX),
  CPUTime INT,
  DiskIO INT,
  LastBatch VARCHAR(MAX),
  ProgramName VARCHAR(MAX),
  SPID_1 INT,
  REQUESTID INT
)
INSERT INTO @Table EXEC sp_who2

SELECT * FROM @Table
WHERE ProgramName LIKE 'Microsoft%'
AND LOGIN NOT LIKE '%sa%'
AND DBName NOT LIKE 'master'
ORDER BY LOGIN DESC, HostName;

--What project is a package located in
select [status], start_time, end_time, datediff(s,start_time,end_time) duration, 
project_name, package_name, cpu_count, process_id, environment_name
from SSISDB.catalog.executions
where package_name LIKE '%std_change%'
--AND start_time > DATEADD(day, -1, CAST(GETDATE() AS date))
order by duration DESC


--Compare two statements to see where the duplicates are vs original view
Select * 
FROM 
	(Select COUNT(u_change_type) AS u_change_type_Count, Order_Line_Number
	FROM ##TmpNRR_V1
	GROUP by Order_Line_Number) AS V1
LEFT JOIN 
	(Select COUNT(u_change_type) AS u_change_type_Count, Order_Line_Number
	FROM ##TmpNRR_V2
	GROUP by Order_Line_Number) V2 ON V1.Order_Line_Number = V2.Order_Line_Number
WHERE V1.u_change_type_Count <> V2.u_change_type_Count


--Data types per table / per column
SELECT 
    c.name 'Column Name',
    t.Name 'Data type',
    c.max_length 'Max Length',
    c.precision ,
    c.scale ,
    c.is_nullable,
    ISNULL(i.is_primary_key, 0) 'Primary Key'
FROM    
    sys.columns c
INNER JOIN 
    sys.types t ON c.user_type_id = t.user_type_id
LEFT OUTER JOIN 
    sys.index_columns ic ON ic.object_id = c.object_id AND ic.column_id = c.column_id
LEFT OUTER JOIN 
    sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
WHERE
    c.object_id = OBJECT_ID('u_cost_base')
AND c.name IN ('u_number'
,'sys_created_by'
,'sys_created_on'
,'sys_id'
,'sys_updated_by'
,'sys_updated_on'
,'u_cost_centre'
,'dv_u_cost_centre'
,'u_cost_nominal'
,'u_lob'
,'dv_u_lob'
,'u_status')

--Drop clustered index and move table to another filegroup. 
ALTER TABLE dbo.sys_audit DROP CONSTRAINT [PK__snowmirr__8A08B5C101E3F84A] WITH (MOVE TO [Secondary])
GO
ALTER TABLE sys_audit ADD CONSTRAINT PK_sys_audit PRIMARY KEY(sys_id)
GO


/*Sys.messages stores all the error messages in SQL Server, can filter by event type. 
All Application code should check for error 1205 is deadlock victim error. 
Could be that two SPs are asking for the same resources, reconfigure
the SPs so they deal with different resources no crossover and boom you�ve fixed the error. */
SELECT * FROM sys.messages

--Which Database is a SP in?
EXEC sp_msforeachdb 
'if exists(select 1 from [?].sys.objects where name=''sp_readrequest'')
select ''?'' as FoundInDatabase from [?].sys.objects where name=''sp_readrequest'''


-- List of all DMOs (DMVs & DMFs)
SELECT name, 
       type, 
       type_desc
FROM sys.system_objects so
WHERE so.name LIKE 'dm_%'
ORDER BY so.name;

--List all synonyms on server
SELECT
s.name, 
COALESCE(PARSENAME(s.base_object_name,4),@@servername) AS serverName, 
COALESCE(PARSENAME(s.base_object_name,3),DB_NAME(DB_ID())) AS dbName, 
COALESCE(PARSENAME(s.base_object_name,2),SCHEMA_NAME(SCHEMA_ID())) AS schemaName, 
PARSENAME(s.base_object_name,1) AS objectName 
FROM sys.synonyms s

--View cached query plans
SELECT cplan.usecounts, cplan.objtype, qtext.text, qplan.query_plan
FROM sys.dm_exec_cached_plans AS cplan
CROSS APPLY sys.dm_exec_sql_text(plan_handle) AS qtext
CROSS APPLY sys.dm_exec_query_plan(plan_handle) AS qplan
ORDER BY cplan.usecounts DESC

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

-- find indexes where fragmentation is greater than 50%
SELECT i.name Index_Name
 , avg_fragmentation_in_percent
 , db_name(database_id)
 , i.object_id
 , i.index_id
 , index_type_desc
FROM sys.dm_db_index_physical_stats(db_id('AdventureWorks2017'),object_id('person.address'),NULL,NULL,'DETAILED') ps
 INNER JOIN sys.indexes i ON ps.object_id = i.object_id 
 AND ps.index_id = i.index_id
WHERE avg_fragmentation_in_percent > 50 

--Same col names across tables
SELECT      c.name, string_agg(t.name, ', ')
FROM        sys.columns c
JOIN        sys.tables  t   ON c.object_id = t.object_id
WHERE T.name IN ('SNOW_x_saw_crm_account','SNOW_x_saw_crm_account_account')
group by c.name
ORDER BY c.Name

--How fragmented are the logs -if this number is high (>10,000s) then maybe the 
--log file fragmentation is the culprit for slow DB
select count(*) from sys.dm_db_log_info ( db_id() )


--Compatibility levels. 
SELECT compatibility_level, name
FROM sys.databases --WHERE name = 'AdventureWorks2022';  
GO  

ALTER DATABASE AdventureWorks2022  
SET COMPATIBILITY_LEVEL = 160;  


--Where are the files stored
USE master;
SELECT 
  name 'Logical Name', 
  physical_name 'File Location'
FROM sys.master_files;

--Find me every column of a specific data type (Varchar(MAX))
SELECT table_name [Table Name], column_name [Column Name]
FROM information_schema.columns where data_type = 'VARCHAR'
and character_maximum_length=-1

--Permissions on the database
EXEC sp_helprotect NULL, NULL, dbo

EXEC sp_helprotect NULL, NULL, dbo


-- File group info
SELECT DS.name AS DataSpaceName 
  ,AU.type_desc AS AllocationDesc 
  ,AU.total_pages / 128 AS TotalSizeMB 
  ,AU.used_pages / 128 AS UsedSizeMB 
  ,AU.data_pages / 128 AS DataSizeMB 
  ,SCH.name AS SchemaName 
  ,OBJ.type_desc AS ObjectType       
  ,OBJ.name AS ObjectName 
  ,IDX.type_desc AS IndexType 
  ,IDX.name AS IndexName 
FROM sys.data_spaces AS DS 
 INNER JOIN sys.allocation_units AS AU 
     ON DS.data_space_id = AU.data_space_id 
 INNER JOIN sys.partitions AS PA 
     ON (AU.type IN (1, 3)  
         AND AU.container_id = PA.hobt_id) 
        OR 
        (AU.type = 2 
         AND AU.container_id = PA.partition_id) 
 INNER JOIN sys.objects AS OBJ 
     ON PA.object_id = OBJ.object_id 
 INNER JOIN sys.schemas AS SCH 
     ON OBJ.schema_id = SCH.schema_id 
 LEFT JOIN sys.indexes AS IDX 
     ON PA.object_id = IDX.object_id 
        AND PA.index_id = IDX.index_id 
WHERE  DS.name = 'SECONDARY'
ORDER BY DS.name 
    ,SCH.name 
    ,OBJ.name 
    ,IDX.name

-- find indexes where fragmentation is greater than 50%
SELECT i.name Index_Name
 , avg_fragmentation_in_percent
 , db_name(database_id)
 , i.object_id
 , i.index_id
 , index_type_desc
FROM sys.dm_db_index_physical_stats(db_id('AdventureWorks2017'),object_id('person.address'),NULL,NULL,'DETAILED') ps
 INNER JOIN sys.indexes i ON ps.object_id = i.object_id 
 AND ps.index_id = i.index_id
WHERE avg_fragmentation_in_percent > 50 

--List all jobs / steps
SELECT 
    [sJOB].[job_id] AS [JobID]
    , [sJOB].[name] AS [JobName]
    ,step.step_name
    ,step.command
FROM
    [msdb].[dbo].[sysjobs] AS [sJOB]
    LEFT JOIN [msdb].dbo.sysjobsteps step ON sJOB.job_id = step.job_id

WHERE [sJOB].[name] = 'Sales'


--List objects in DB
SELECT name AS [Name], 
       SCHEMA_NAME(schema_id) AS schema_name, 
       type_desc, 
       create_date, 
       modify_date
FROM sys.objects
WHERE type ='u'
[Name] = 'DIM_ACCOUNT'

--list all duplicate data, self join. 
SELECT a.sys_id, a.name, a.parent_account, a.dv_parent_account
, a.sys_created_on, a.u_legal_entity, A.ENTRY_DATE
FROM SNOW_x_saw_crm_account a
--We join the table back onto itself by using a sub query
JOIN (SELECT MAX(sys_id) AS b_sys_id, [sys_created_on], COUNT(*) AS BCount
FROM SNOW_x_saw_crm_account 
GROUP BY sys_id, [sys_created_on]
HAVING count(sys_id) > 1 ) b --alias sub query
ON a.sys_id = b.b_sys_id -- join sub query onto main table
ORDER BY a.sys_id


--Detect UNICODE usage
SELECT DISTINCT([account])
FROM dbo.x_saw_crm_activity
WHERE [account] <> CONVERT(varchar, [account])



SELECT DISTINCT schema_name(tab.schema_id) as schema_name,
    tab.name as table_name
FROM sys.tables as tab
    INNER JOIN sys.columns as col
        on tab.object_id = col.object_id
    LEFT JOIN sys.types as t
    on col.user_type_id = t.user_type_id
WHERE tab.name LIKE '%Provisioning%'

--info on active sessions and what queries they are running 
SELECT	s.session_id
		, s.login_time
		, s.login_name
		, s.is_user_process
		, [text]
FROM sys.dm_exec_sessions s
INNER JOIN sys.dm_exec_requests r ON r.session_id = s.session_id
OUTER APPLY sys.dm_exec_sql_text(sql_handle)
--CROSS APPLY sys.dm_exec_sql_text(sql_handle)





--Info on all jobs  / steps ordered. 
SELECT
	jv.name,
	jv.description,
	jv.start_step_id,
	js.step_id,
	js.step_name
FROM msdb.dbo.sysjobs_view jv
LEFT JOIN msdb.dbo.sysjobsteps js ON jv.job_id = js.job_id 
--GROUP BY jv.Name, jv.description, js.step_name
ORDER BY jv.name, js.step_id


SELECT u_single_mrr 
FROM SNOW_x_saw_crm_line_item
SELECT u_single_mrr 
FROM SNOW_x_saw_crm_line_item_change


--Clear out cache to test queries
CHECKPOINT 
DBCC FreeProcCache
DBCC FreeSystemCache
DBCC DropCleanBuffers --SysAdmin required

--List all stats 
SELECT s.name AS statistics_name
      ,c.name AS column_name
      ,sc.stats_column_id
FROM sys.stats AS s
INNER JOIN sys.stats_columns AS sc
    ON s.object_id = sc.object_id AND s.stats_id = sc.stats_id
INNER JOIN sys.columns AS c
    ON sc.object_id = c.object_id AND c.column_id = sc.column_id
	WHERE s.object_id = OBJECT_ID('SNOW_u_billing_account');




--Give me all open transactions
SELECT  der.session_id, der.wait_type, der.wait_time,
           der.status as requestStatus,
            des.login_name,
           CAST(db_name(der.database_id) as varchar(30)) as databaseName,
           des.program_name,
           der.command as commandType,
           execText.text as objectText,
           case when der.statement_end_offset = -1 then '--see objectText--'
                 else SUBSTRING(execText.text, der.statement_start_offset/2,
                                      (der.statement_end_offset - der.statement_start_offset)/2)
           end AS currentExecutingCommand,
           der.open_transaction_count
FROM sys.dm_exec_sessions des
    JOIN sys.dm_exec_requests as der ON der.session_id = des.session_id
        cross apply sys.dm_exec_sql_text(der.sql_handle) as execText
WHERE des.session_id <> @@spid --eliminate the current connection



--Run on the database you wish to restore the permissions on
--Example 1
IF NOT EXISTS (
				SELECT name 
				FROM [sys].[database_principals]
                WHERE name = N'BI24'
			)
BEGIN
	CREATE USER [BI24] FOR LOGIN [BI24]
END

EXEC sp_addrolemember N'db_datareader', N'BI24'
GO

--Example 2

IF NOT EXISTS (
				SELECT name 
				FROM [sys].[database_principals]
                WHERE name = N'BI24'
			)
BEGIN
	CREATE USER [BI24] FOR LOGIN [BI24]
END

EXEC sp_addrolemember N'db_datareader', N'BI24'
GO

GRANT SELECT ON DATABASE::Report_repository TO BI24
GO




SELECT name, collation_name  
FROM sys.databases  
WHERE name = N'Data_Mart';  
GO  


/*******************Index Usage********************/
--current index useage
SELECT OBJECT_NAME(ixu.object_id, DB_ID('Data_Mart')) AS [Object Name]
	, ix.[name] AS [Index Name]
	, ixu.user_seeks + ixu.user_scans + ixu.user_lookups AS [user reads]
	, ixu.user_updates
FROM sys.dm_db_index_usage_stats ixu	
	INNER JOIN Data_Mart.sys.indexes ix ON ixu.[object_id] = ix.[object_id] 
	AND ixu.index_id = ix.index_id
WHERE ixu.database_id = DB_ID('Data_Mart')
--ORDER BY user_reads DESC

--Unused indexes
SELECT OBJECT_NAME(ix.object_id) AS [Object Name]
	, ix.[name]
FROM sys.Indexes ix
	INNER JOIN sys.objects o ON ix.object_id = o.object_id
WHERE ix.index_id NOT IN (	--referencial subquery 
		SELECT ixu.index_id 
		FROM sys.dm_db_index_usage_stats ixu
		WHERE ixu.object_id = ix.object_id
		AND ixu.index_id = ix.index_id
		AND database_id = DB_ID()
		) 
	AND o.[type] = 'U' --User created Indexes
ORDER BY OBJECT_NAME(ix.object_id) ASC;


--What files does the DB have and where are they stored

EXEC SP_HELPDB Data_Mart


--Where are all the SQL files stored on the server?
USE master;
SELECT�
� name 'Logical Name',�
� physical_name 'File Location'
FROM sys.master_files;

--@ECHO ON SET "SERVER_NAME=*SERVER*" SET "DB... by Anthony Johnston



--List all sysadmins on server
SELECT name,type_desc,is_disabled, create_date
FROM master.sys.server_principals
WHERE IS_SRVROLEMEMBER ('sysadmin',name) = 1
ORDER BY name


/**************************************************
********************* DP 300 *********************
**************************************************/

/* Map session Ids to Thread IDs
Once you know the OS Thread ID, you can further take your investigation 
with Windows Performance Monitor commonly known as PerfMon. 
Please note that the script here will not list any sleeping 
thread but will list all the rest of the threads.*/
SELECT osTask.session_id, osThreads.os_thread_id,
osTask.scheduler_id, osTask.task_state
FROM sys.dm_os_tasks AS osTask
INNER JOIN sys.dm_os_threads AS osThreads
ON osTask.worker_address = osThreads.worker_address
WHERE osTask.session_id IS NOT NULL
ORDER BY osTask.session_id;
GO 



/*******************************************************************
	Useful Queries
*******************************************************************/



--This will tell you the number of times a query has been executed and the longest query to execute.
SELECT *
       FROM sys.dm_exec_query_stats AS a
CROSS APPLY sys.dm_exec_sql_text(a.sql_handle) AS b 
   ORDER BY execution_count DESC


--slowest 100 queries:

    SELECT TOP 100
            [Object_Name] = object_name(st.objectid),
            creation_time, 
            last_execution_time, 
            total_cpu_time = total_worker_time / 1000, 
            avg_cpu_time = (total_worker_time / execution_count) / 1000,
            min_cpu_time = min_worker_time / 1000,
            max_cpu_time = max_worker_time / 1000,
            last_cpu_time = last_worker_time / 1000,
            total_time_elapsed = total_elapsed_time / 1000 , 
            avg_time_elapsed = (total_elapsed_time / execution_count) / 1000, 
            min_time_elapsed = min_elapsed_time / 1000, 
            max_time_elapsed = max_elapsed_time / 1000, 
            avg_physical_reads = total_physical_reads / execution_count,
            avg_logical_reads = total_logical_reads / execution_count,
            execution_count, 
            SUBSTRING(st.text, (qs.statement_start_offset/2) + 1,
                  (
                        (
                              CASE statement_end_offset
                                    WHEN -1 THEN DATALENGTH(st.text)
                                    ELSE qs.statement_end_offset
                              END 
                              - qs.statement_start_offset
                        ) /2
                  ) + 1
            ) as statement_text
       FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st 
   ORDER BY total_worker_time / execution_count DESC


-- Most used queries
DECLARE @schema sysname = 'Sales'
DECLARE @object sysname = 'Customers'

SELECT 
    refed.referenced_minor_name
    , COUNT(1) AS refCount
    , STRING_AGG(CONCAT(refing.referencing_schema_name,'.', refing.referencing_entity_name), ' | ') AS refingAggregate
FROM sys.dm_sql_referencing_entities(CONCAT(@schema,'.',@object) , 'object') AS refing
CROSS APPLY sys.dm_sql_referenced_entities(CONCAT(refing.referencing_schema_name, '.', refing.referencing_entity_name), 'object') AS refed
WHERE 
    refed.referenced_schema_name = @schema
    AND refed.referenced_entity_name = @object
    AND refed.referenced_minor_name IS NOT NULL
GROUP BY refed.referenced_minor_name
ORDER BY refCount DESC





--Search all tables in DB for value
DECLARE @SearchStr nvarchar(100)
SET @SearchStr = 'Trade' 
CREATE TABLE #Results (ColumnName nvarchar(370), ColumnValue nvarchar(3630))
SET NOCOUNT ON
DECLARE @TableName nvarchar(256), @ColumnName nvarchar(128), @SearchStr2 nvarchar(110)
SET  @TableName = ''
SET @SearchStr2 = QUOTENAME('%' + @SearchStr + '%','''')
WHILE @TableName IS NOT NULL
BEGIN
    SET @ColumnName = ''
    SET @TableName = 
    (
        SELECT MIN(QUOTENAME(TABLE_SCHEMA) + '.' + QUOTENAME(TABLE_NAME))
        FROM     INFORMATION_SCHEMA.TABLES
        WHERE         TABLE_TYPE = 'BASE TABLE'
            AND    QUOTENAME(TABLE_SCHEMA) + '.' + QUOTENAME(TABLE_NAME) > @TableName
            AND    OBJECTPROPERTY(
                    OBJECT_ID(
                        QUOTENAME(TABLE_SCHEMA) + '.' + QUOTENAME(TABLE_NAME)
                         ), 'IsMSShipped'
                           ) = 0
    )
    WHILE (@TableName IS NOT NULL) AND (@ColumnName IS NOT NULL)    
    BEGIN
        SET @ColumnName =
        (
            SELECT MIN(QUOTENAME(COLUMN_NAME))
            FROM     INFORMATION_SCHEMA.COLUMNS
            WHERE         TABLE_SCHEMA    = PARSENAME(@TableName, 2)
                AND    TABLE_NAME    = PARSENAME(@TableName, 1)
                AND    DATA_TYPE IN ('char', 'varchar', 'nchar', 'nvarchar', 'int', 'decimal')
                AND    QUOTENAME(COLUMN_NAME) > @ColumnName
        )
        IF @ColumnName IS NOT NULL         
        BEGIN
            INSERT INTO #Results
            EXEC
            (
                'SELECT ''' + @TableName + '.' + @ColumnName + ''', LEFT(' + @ColumnName + ', 3630) FROM ' + @TableName + ' (NOLOCK) ' +
                ' WHERE ' + @ColumnName + ' LIKE ' + @SearchStr2
            )
        END
    END   
END 
SELECT ColumnName, ColumnValue FROM #Results 
DROP TABLE #Results