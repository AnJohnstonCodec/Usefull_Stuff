/*******************************************************************
			Indexes
*******************************************************************/
--Show index fragmentation
SELECT S.name as 'Schema',
T.name as 'Table',
I.name as 'Index',
DDIPS.avg_fragmentation_in_percent,
DDIPS.page_count					--object id
FROM sys.dm_db_index_physical_stats (DB_ID(), 546205096--NULL
, NULL, NULL, NULL) AS DDIPS
INNER JOIN sys.tables T on T.object_id = DDIPS.object_id
INNER JOIN sys.schemas S on T.schema_id = S.schema_id
INNER JOIN sys.indexes I ON I.object_id = DDIPS.object_id
AND DDIPS.index_id = I.index_id
WHERE DDIPS.database_id = DB_ID()
and I.name is not null
AND DDIPS.avg_fragmentation_in_percent > 0
AND T.Name = 'TransactionDimension'
ORDER BY DDIPS.avg_fragmentation_in_percent desc


SELECT OBJECT_ID('DataWarehouseCore.TransactionDimension') AS object_id;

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

ALTER INDEX indexName  ON mySchema.myTable REBUILD
ALTER INDEX indexName ON mySchema.myTable REORGANIZE

--Index Rebuild
ALTER INDEX [IX_Address_StateProvinceID] ON [Person].[Address] REBUILD PARTITION = ALL 
WITH (PAD_INDEX = OFF, 
    STATISTICS_NORECOMPUTE = OFF, 
    SORT_IN_TEMPDB = OFF, 
    IGNORE_DUP_KEY = OFF, 
    ONLINE = OFF, 
    ALLOW_ROW_LOCKS = ON, 
    ALLOW_PAGE_LOCKS = ON)


--Updates stats for all user created tables in the DB
EXEC sp_updatestats

--updates stats for a specific table 
UPDATE STATISTICS dbo.SNOW_x_saw_crm_opportunity [name of index]
WITH FULLSCAN
--WITH SAMPLE 10 PERCENT
--WITH RESAMPLE
--, PERSIST_SAMPLE_PERCENT = ON




--Index Usage Stats
SELECT  DB_NAME() AS DatabaseName
	   ,SCHEMA_NAME(s.schema_id) +'.'+OBJECT_NAME(i.OBJECT_ID) AS TableName
	   ,i.name AS IndexName
	   ,ius.user_seeks AS Seeks
	   ,ius.user_scans AS Scans
	   ,ius.user_lookups AS Lookups
	   ,ius.user_updates AS Updates
	   ,CASE WHEN ps.usedpages > ps.pages THEN (ps.usedpages - ps.pages) ELSE 0 
		  END * 8 / 1024 AS IndexSizeMB
	   ,ius.last_user_seek AS LastSeek
	   ,ius.last_user_scan AS LastScan
	   ,ius.last_user_lookup AS LastLookup
	   ,ius.last_user_update AS LastUpdate
FROM sys.indexes i
INNER JOIN sys.dm_db_index_usage_stats ius ON ius.index_id = i.index_id AND ius.OBJECT_ID = i.OBJECT_ID
INNER JOIN (SELECT sch.name, sch.schema_id, o.OBJECT_ID, o.create_date FROM sys.schemas sch 
			 INNER JOIN sys.objects o ON o.schema_id = sch.schema_id) s ON s.OBJECT_ID = i.OBJECT_ID
LEFT JOIN (SELECT OBJECT_ID, index_id, SUM(used_page_count) AS usedpages,
				    SUM(CASE WHEN (index_id < 2) 
						  THEN (in_row_data_page_count + lob_used_page_count + row_overflow_used_page_count) 
						  ELSE lob_used_page_count + row_overflow_used_page_count 
					   END) AS pages
				FROM sys.dm_db_partition_stats
				GROUP BY object_id, index_id) AS ps ON i.object_id = ps.object_id AND i.index_id = ps.index_id
WHERE OBJECTPROPERTY(i.OBJECT_ID,'IsUserTable') = 1
--optional parameters
AND ius.database_id = DB_ID() --only check indexes in current database
AND i.type_desc = 'nonclustered' --only check nonclustered indexes
AND i.is_primary_key = 0 --do not check primary keys
AND i.is_unique_constraint = 0 --do not check unique constraints
--AND (ius.user_seeks+ius.user_scans+ius.user_lookups) < 1  --only return unused indexes
AND OBJECT_NAME(i.OBJECT_ID) = 'TransactionDimension'--only check indexes on specified table
--AND i.name = 'IX_Your_Index_Name' --only check a specified index
 order by ius.user_seeks --i.name






 ----List all Indexes in DB
 Select i.[name] as index_name,
    substring(column_names, 1, len(column_names)-1) as [columns],
    case when i.[type] = 1 then 'Clustered index'
        when i.[type] = 2 then 'Nonclustered unique index'
        when i.[type] = 3 then 'XML index'
        when i.[type] = 4 then 'Spatial index'
        when i.[type] = 5 then 'Clustered columnstore index'
        when i.[type] = 6 then 'Nonclustered columnstore index'
        when i.[type] = 7 then 'Nonclustered hash index'
        end as index_type,
    case when i.is_unique = 1 then 'Unique'
        else 'Not unique' end as [unique],
    schema_name(t.schema_id) + '.' + t.[name] as table_view, 
    case when t.[type] = 'U' then 'Table'
        when t.[type] = 'V' then 'View'
        end as [object_type]
from sys.objects t
    inner join sys.indexes i
        on t.object_id = i.object_id
    cross apply (select col.[name] + ', '
                    from sys.index_columns ic
                        inner join sys.columns col
                            on ic.object_id = col.object_id
                            and ic.column_id = col.column_id
                    where ic.object_id = t.object_id
                        and ic.index_id = i.index_id
						AND Col.[Name] IN ('client_id','external_id','deleted')
                            order by key_ordinal
                            for xml path ('') ) D (column_names)
where t.is_ms_shipped <> 1

and index_id > 0
order by i.[name]

--List all indexes on a table
DECLARE @TableName  SYSNAME = '%Transaction%';

SELECT  
    i.name AS index_name,
    STRING_AGG(col.name, ', ') 
        WITHIN GROUP (ORDER BY ic.key_ordinal, ic.index_column_id) AS index_columns,
    CASE i.type
        WHEN 1 THEN 'Clustered'
        WHEN 2 THEN 'Nonclustered'
        WHEN 3 THEN 'XML'
        WHEN 4 THEN 'Spatial'
        WHEN 5 THEN 'Clustered columnstore'
        WHEN 6 THEN 'Nonclustered columnstore'
        WHEN 7 THEN 'Nonclustered hash'
    END AS index_type,
    CASE 
        WHEN i.is_unique = 1 THEN 'Unique'
        ELSE 'Not unique'
    END AS is_unique,
    SCHEMA_NAME(t.schema_id) + '.' + t.name AS table_name
FROM sys.tables t
JOIN sys.indexes i 
    ON t.object_id = i.object_id
JOIN sys.index_columns ic 
    ON i.object_id = ic.object_id
   AND i.index_id = ic.index_id
JOIN sys.columns col 
    ON ic.object_id = col.object_id
   AND ic.column_id = col.column_id
WHERE t.is_ms_shipped = 0
  AND i.index_id > 0
  AND t.name LIKE @TableName 
GROUP BY 
    t.schema_id,
    t.name,
    i.name,
    i.type,
    i.is_unique
ORDER BY 
    table_name,
    index_name;

--Missing INdexes
SELECT    DB_NAME(mid.database_id) AS database_name,
    OBJECT_NAME(mid.object_id, mid.database_id) AS table_name,
    migs.user_seeks,
    migs.user_scans,
    migs.last_user_seek,
    migs.avg_total_user_cost AS avg_cost,
    migs.avg_user_impact AS avg_impact,
    'CREATE INDEX [IX_' + OBJECT_NAME(mid.object_id, mid.database_id) + '_' +
        REPLACE(REPLACE(REPLACE(ISNULL(mid.equality_columns, ''), '[', ''), ']', ''), ',', '_') + 
        CASE 
            WHEN mid.inequality_columns IS NOT NULL THEN '_' + REPLACE(REPLACE(REPLACE(mid.inequality_columns, '[', ''), ']', ''), ',', '_') 
            ELSE '' 
        END + '] ON ' + mid.statement + 
        ' (' + ISNULL(mid.equality_columns, '') + 
        CASE 
            WHEN mid.inequality_columns IS NOT NULL AND mid.equality_columns IS NOT NULL THEN ', ' + mid.inequality_columns
            WHEN mid.inequality_columns IS NOT NULL THEN mid.inequality_columns
            ELSE ''
        END + ')' + 
        ISNULL(' INCLUDE (' + mid.included_columns + ')', '') AS create_index_statement
FROM sys.dm_db_missing_index_groups AS mig
JOIN sys.dm_db_missing_index_group_stats AS migs
    ON migs.group_handle = mig.index_group_handle
JOIN sys.dm_db_missing_index_details AS mid
    ON mig.index_handle = mid.index_handle
WHERE mid.database_id = DB_ID()  
AND OBJECT_NAME(mid.object_id, mid.database_id) = 'EmployeeCustomFieldHistoryDimension'
ORDER BY migs.user_seeks * migs.avg_total_user_cost * (migs.avg_user_impact * 0.01) DESC;

DECLARE @TableName SYSNAME = 'TransactionDimension'; 

SELECT
    DB_NAME(mid.database_id) AS database_name,
    OBJECT_SCHEMA_NAME(mid.object_id, mid.database_id) AS schema_name,
    OBJECT_NAME(mid.object_id, mid.database_id) AS table_name,
    migs.user_seeks,
    migs.user_scans,
    migs.last_user_seek,
    migs.avg_total_user_cost AS avg_cost,
    migs.avg_user_impact AS avg_impact,
    'CREATE INDEX [IX_' + OBJECT_SCHEMA_NAME(mid.object_id, mid.database_id) + '_' +
        OBJECT_NAME(mid.object_id, mid.database_id) + '_' +
        REPLACE(REPLACE(REPLACE(ISNULL(mid.equality_columns, ''), '[', ''), ']', ''), ',', '_') + 
        CASE 
            WHEN mid.inequality_columns IS NOT NULL THEN '_' + REPLACE(REPLACE(REPLACE(mid.inequality_columns, '[', ''), ']', ''), ',', '_') 
            ELSE '' 
        END + '] ON [' + OBJECT_SCHEMA_NAME(mid.object_id, mid.database_id) + '].[' +
        OBJECT_NAME(mid.object_id, mid.database_id) + '] (' + ISNULL(mid.equality_columns, '') + 
        CASE 
            WHEN mid.inequality_columns IS NOT NULL AND mid.equality_columns IS NOT NULL THEN ', ' + mid.inequality_columns
            WHEN mid.inequality_columns IS NOT NULL THEN mid.inequality_columns
            ELSE ''
        END + ')' + 
        ISNULL(' INCLUDE (' + mid.included_columns + ')', '') AS create_index_statement
FROM sys.dm_db_missing_index_groups AS mig
JOIN sys.dm_db_missing_index_group_stats AS migs
    ON migs.group_handle = mig.index_group_handle
JOIN sys.dm_db_missing_index_details AS mid
    ON mig.index_handle = mid.index_handle
WHERE mid.database_id = DB_ID()
  AND OBJECT_NAME(mid.object_id, mid.database_id) = @TableName
ORDER BY migs.user_seeks * migs.avg_total_user_cost * (migs.avg_user_impact * 0.01) DESC;

--Give me wait types
	SELECT 
    r.session_id,
    DB_NAME(r.database_id) AS database_name,
    OBJECT_NAME(st.objectid, st.dbid) AS procedure_name,
    r.status,
    r.blocking_session_id,
    r.cpu_time,
    r.total_elapsed_time,
    r.wait_type,
    r.wait_time,
    r.last_wait_type
FROM sys.dm_exec_requests AS r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) AS st

SELECT OBJECT_ID('DataWarehouseCore.TransactionDimension') AS object_id;

--query stats to find problem SPs by physical reads - usually the issue
SELECT TOP 100
    qs.total_physical_reads,
    qs.execution_count,
    CAST(qs.total_physical_reads / qs.execution_count AS NUMERIC(10, 1)) AS avg_physical_reads,
    qs.total_worker_time,
    qs.total_elapsed_time,
    qt.text
FROM
    sys.dm_exec_query_stats AS qs
CROSS APPLY
    sys.dm_exec_sql_text(qs.sql_handle) AS qt
WHERE
    qs.execution_count > 0
ORDER BY
    avg_physical_reads DESC;