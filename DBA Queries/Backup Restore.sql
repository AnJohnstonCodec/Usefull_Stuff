--restore history - when was last backup?
SELECT  [restore_date]
      ,[destination_database_name]
      ,[user_name]
      ,[backup_set_id]
      ,[restore_type]
      ,[replace]
      ,[recovery]
      ,[restart]
  FROM [msdb].[dbo].[restorehistory]
  WHERE [destination_database_name] IN 
  ('WeeklyRestore_MorganSindallMSite' , 'WeeklyRestore_BalfourBeattyMSite')
  ORDER BY restore_date DESC

  
SELECT  
    d.name AS database_name,
    rh.restore_date,
    rh.destination_database_name,
    rh.user_name,
    rh.restore_type
FROM msdb.dbo.restorehistory rh
JOIN sys.databases d 
    ON rh.destination_database_name = d.name
WHERE d.name LIKE 'HRS.MSiteMicro.Report'
ORDER BY rh.restore_date DESC;

--Percent complete 
SELECT 
    r.session_id,
    r.command,
    r.status,
    r.percent_complete,
    r.start_time,
    DATEDIFF(MINUTE, r.start_time, GETDATE()) AS Elapsed_Minutes,
    r.estimated_completion_time / 1000 / 60 AS Est_Remaining_Minutes,
    (r.percent_complete / 100.0) * DATEDIFF(MINUTE, r.start_time, GETDATE()) /
        NULLIF(r.percent_complete, 0) * (100 - r.percent_complete) AS Approx_Minutes_Left,
    DB_NAME(r.database_id) AS DatabaseName,
    s.host_name,
    s.login_name,
    s.program_name,
    t.text AS SqlText
FROM sys.dm_exec_requests r
JOIN sys.dm_exec_sessions s ON r.session_id = s.session_id
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE r.session_id = 59;   -- replace with the actual SPID 59

GO

--Size of database files
SELECT DB_NAME(database_id) AS database_name, 
    type_desc, 
    name AS FileName, 
    size/128.0 AS CurrentSizeMB
FROM sys.master_files
WHERE database_id > 6 AND type IN (0,1)



/********************** RDS ****************************/
/*
https://eu-west-2.console.aws.amazon.com/s3/buckets/mslive-rds-backup?region=eu-west-2#
mslive-rds-backup - Powershell Bucket
*/
-- check status
EXEC msdb.dbo.rds_task_status @task_id = 4;
-- take the backup
exec msdb.dbo.rds_backup_database 
@source_db_name = 'HRS.MSiteMicro.LabourHours'
, @s3_arn_to_backup_to = 'arn:aws:s3:::mslive-rds-backup/HRS.MSiteMicro.LabourHours.20250825.Full.bak'
, @overwrite_S3_backup_file = 1;


/********************************************************/


--Where are the files stored
USE master;
SELECT 
  name 'Logical Name', 
  physical_name 'File Location'
FROM sys.master_files
ORDER BY name;


--Backup / Transaction Logs / Restore 
--To remove red error underline activate SQLCMD mode (Query > SQLCMD Mode)
-- Backup specific Filegroup

--Copy only backup to restore to a new DB
BACKUP DATABASE [MSite] --[$(DBName)]
       TO DISK = N'C:\Temp\DBBackups\MSite.bak' -- replace with file location on your local
       WITH DESCRIPTION = N'MSite backup',
       NOFORMAT, INIT,
       SKIP, NOREWIND, NOUNLOAD, STATS = 5, COPY_ONLY;


BACKUP DATABASE [_Maintenance] --[$(DBName)]
       TO DISK = N'C:\Temp\DBBackups\_Maintenance.bak'
       WITH DESCRIPTION = N'_Maintenance backup',
       NOFORMAT, INIT,
       SKIP, NOREWIND, NOUNLOAD, STATS = 5, COPY_ONLY;

	GO 

	/************** Take RDS backup to S3 ******************************/
	
	-- check status
	EXEC msdb.dbo.rds_task_status @task_id = 6;
	-- take the backup
	exec msdb.dbo.rds_backup_database 
	@source_db_name = 'HRS.MSiteMicro.Report'
	, @s3_arn_to_backup_to = 'arn:aws:s3:::mslive-rds-backup/HRS.MSiteMicro.Report.20250930.Full.bak'
	, @overwrite_S3_backup_file = 1;

	/**************************PowerShell *******************************
	param(
        [string] $datasource = ".",
        [string] $connectionString = "server=.;database=master;trusted_connection=true;",
        [string] $pBucketName = "mslive-rds-backup",
        [string] $pKey = "HRS.MSiteMicro.Requisitioning.20250826.Full.bak",
        [string] $pFile = "F:\ForAnon\Files\HRS.MSiteMicro.Requisitioning.20250826.Full.bak",
        [string] $DBName = "HRS.MSiteMicro.Requisitioning_Restored"
      )


	#Import-Module "C:\Program Files (x86)\AWS Tools\PowerShell\AWSPowerShell\AWSPowerShell.psd1"
	#Get-AWSCredential -ListProfileDetail
	#Set-AWSCredential -AccessKey AKIAIOSFODNN7EXAMPLE -SecretKey wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY -StoreAs MyProfileName

	Read-S3Object -BucketName $pBucketName -Key $pKey -File $pFile -Region eu-west-2 
	#Read
	
	#Restore-SqlDatabase -ServerInstance $datasource -SqlCredential $connectionString -Database $DBName -BackupFile $pFile  #-ReplaceDatabase 

	********************************************************************/
	/************* Msite New instance Sytnax ***************************/

	BACKUP DATABASE [MSiteStandardMSite] --[$(DBName)]
    TO DISK = N'F:\FullBackup\MSiteStandardMSite.bak' -- replace with file location on your local
    WITH DESCRIPTION = N'MSiteStandardMSite',
    NOFORMAT, INIT,
    SKIP, NOREWIND, NOUNLOAD, STATS = 5;

	--If restoring a new DB, use this command to locate the mdf / ldf files
	RESTORE FILELISTONLY 
	FROM DISK = N'F:\ForAnon\Files\HRS.MSiteMicro.LabourHours.20250825.Full.bak'	

	RESTORE DATABASE [HRS.MSiteMicro.LabourHours_Restored]
    FROM DISK =  N'F:\ForAnon\Files\HRS.MSiteMicro.LabourHours.20250825.Full.bak' WITH RECOVERY
	--Use bottom section for Restoring backup to a new DB - renaming mdf / ldf files
	,FILE = 1, NOUNLOAD, STATS = 10,  
   MOVE 'HRS.MSiteMicro.LabourHours' TO 'D:\DATA\HRS.MSiteMicro.LabourHours_Restored.mdf'
  , MOVE 'HRS.MSiteMicro.LabourHours_log' TO 'D:\DATA\HRS.MSiteMicro.LabourHours_Restored_log.ldf'
  GO

  /************* Msite New instance Sytnax ***************************/

  
  --Where are the files stored
	USE master;
	SELECT 
	  name 'Logical Name', 
	  physical_name 'File Location'
	FROM sys.master_files
	ORDER BY name;

  --If restoring a new DB, use this command to locate the mdf / ldf files
  RESTORE FILELISTONLY 
	FROM DISK = N'F:\Backup\HRS.MSiteMicro.Report.20250528.Full.bak'

	USE master
	ALTER DATABASE [MSite.SSIS.Source2]
	SET SINGLE_USER WITH ROLLBACK IMMEDIATE
--
	RESTORE DATABASE [HRS.MSiteMicro.Report_Restored]
    FROM DISK =  N'F:\Backup\HRS.MSiteMicro.Report.20250528.Full.bak' WITH RECOVERY, REPLACE
	--Use bottom section for Restoring backup to a new DB - renaming mdf / ldf files
	,FILE = 1, NOUNLOAD, STATS = 10,
   MOVE 'HRS.MSiteMicro.Report' TO 'D:\Data\HRS.MSiteMicro.Report_Restored.mdf'
  , MOVE 'HRS.MSiteMicro.Report_log' TO 'E:\Log\HRS.MSiteMicro.Report_Restored_log.ldf' --, MOVE N ''
  GO

  ALTER DATABASE [WeeklyRestore_MCLHMSite] SET SINGLE_USER WITH ROLLBACK IMMEDIATE
RESTORE DATABASE [WeeklyRestore_MCLHMSite]
    FROM DISK =  N'F:\Backup\mclhmsite_backup_2025_06_08_003000_7285255.FULL.bak' WITH RECOVERY, REPLACE
	--Use bottom section for Restoring backup to a new DB - renaming mdf / ldf files
	,FILE = 1, NOUNLOAD, STATS = 10,  
   MOVE 'MCLHMSite' TO 'D:\DATA\MCLHMSite.mdf'
  , MOVE 'MCLHMSite_log' TO 'E:\LOG\MCLHMSite_log.ldf'
  ALTER DATABASE [MSite.SSIS.Source2]
	SET MULTI_USER 

  
/* Exclusive access could not be obtained because the database is in use. 
Use the following command to gain exclusive access then run your restore command*/
USE master
ALTER DATABASE [HRS.MSiteMicro.Report] 
SET SINGLE_USER WITH ROLLBACK IMMEDIATE

RESTORE DATABASE [HRS.MSiteMicro.Course]
FROM DISK =  N'C:\Temp\DBBackups\Course_backup.bak' WITH RECOVERY, REPLACE

--Set back to multi user 
USE master
ALTER DATABASE [HRS.MSiteMicro.Report] 
SET MULTI_USER 
  
--Restore backup to a new DB - renaming mdf / ldf files
	RESTORE DATABASE [AdventureWorks2022]
    FROM DISK =  N'C:\Temp\DBBackups\AdventureWorks2022.bak' WITH RECOVERY, REPLACE,
   FILE = 1, NOUNLOAD, STATS = 10,
   MOVE 'AdventureWorks2022' TO 'C:\Program Files\Microsoft SQL Server\MSSQL16.MSSQLSERVER01\MSSQL\DATA\AdventureWorks2022.mdf'
  , MOVE 'AdventureWorks2022_log' TO 'C:\Program Files\Microsoft SQL Server\MSSQL16.MSSQLSERVER01\MSSQL\DATA\_AdventureWorks2022_log.ldf' --, MOVE N ''
  GO

--Restore backup to a new DB - renaming mdf / ldf files
	RESTORE DATABASE [HRS.MSiteMicro.Attendance.Source2]
    FROM DISK =  N'C:\Temp\DBBackups\HRS.MSiteMicro.Attendance.bak' WITH RECOVERY, REPLACE,
   FILE = 1, NOUNLOAD, STATS = 10,
   MOVE 'HRS.MSiteMicro.Attendance' TO 'C:\Program Files\Microsoft SQL Server\MSSQL15.MSSQLSERVER\MSSQL\DATA\HRS.MSiteMicro.Attendance.Source2.mdf'
  , MOVE 'HRS.MSiteMicro.Attendance_log' TO 'C:\Program Files\Microsoft SQL Server\MSSQL15.MSSQLSERVER\MSSQL\DATA\HRS.MSiteMicro.Attendance.Source2_log.ldf' --, MOVE N ''
  GO



BACKUP DATABASE MSite --[$(DBName)]
       TO DISK = N'F:\DB Backups\Data_Mart_FULL_20230103.bak' --Where it's being stored
       WITH DESCRIPTION = N'Data_Mart - Full Database Backup', --Name of backup
       NOFORMAT, INIT,
       SKIP, COPY_ONLY
GO

USE [$(DBName)];
GO
 
-- create a table SQLTest to test transaction log
CREATE TABLE SQLTest (
    SQLTestID INT IDENTITY(1,1) PRIMARY KEY,
    TestName varchar(100)
);
GO
INSERT SQLTest (authorName) VALUES ('Brain Lockwood'),('Ahmad Yaseen'),('Samir Behara'),('Luna Cvetovic'),('Prashanth Jayaram')
GO

SELECT * FROM SQLTest;
GO

--Backup Transaction Log
BACKUP LOG [$(DBName)]
TO DISK = 'F:\DB Backups\Data_Mart.TRN' WITH NOFORMAT, NOINIT,  
NAME = N'LogBackup_Data_Mart', SKIP, NOREWIND, NOUNLOAD, COMPRESSION, STATS = 10
GO

RESTORE FILELISTONLY FROM DISK='F:\DB Backups\Data_Mart_FULL_20221229.bak'

--See filesnames for use in next step
RESTORE FILELISTONLY
FROM DISK = N'F:\DB Backups\Data_Mart_FULL_20221229.bak'

--Fix for Exclusive access could not be obtained because the database is in use.
alter database Data_Mart_Recovery set offline with rollback immediate
--Set as Read Write
alter database Data_Mart_Recovery set online


BACKUP DATABASE [Staging] --[$(DBName)]
       TO DISK = N'F:\DB Backups\Staging.bak'
       WITH DESCRIPTION = N'Staging - Full Database Backup',
       NOFORMAT, INIT,
       SKIP, NOREWIND, NOUNLOAD, STATS = 5
GO
--Backup Transaction Log
BACKUP LOG [Staging]
TO DISK = 'F:\DB Backups\Staging.TRN' WITH NOFORMAT, NOINIT,  
NAME = N'LogBackup_Staging', SKIP, NOREWIND, NOUNLOAD, COMPRESSION, STATS = 10
GO

DBCC SHRINKFILE (DatabaseName_log, 0);

ALTER DATABASE [Staging]
SET SINGLE_USER
--This rolls back all uncommitted transactions in the db.
WITH ROLLBACK IMMEDIATE
GO

--MOVE N'YOUR logical name of data file as shown by RESTORE FILELISTONLY command'
RESTORE DATABASE [Staging]
       FROM DISK = N'F:\DB Backups\Staging.bak' WITH NORECOVERY, REPLACE,
   FILE = 1, NOUNLOAD, STATS = 10,
   MOVE 'Staging' TO 'E:\SQL\Data\Staging.mdf'
  , MOVE 'Staging_log' TO 'E:\SQL\Logs\Staging_log.ldf' --, MOVE N ''
  

ALTER DATABASE [Data_Mart]
SET SINGLE_USER
--This rolls back all uncommitted transactions in the db.
WITH ROLLBACK IMMEDIATE
GO
--MOVE N'YOUR logical name of data file as shown by RESTORE FILELISTONLY command'
RESTORE DATABASE [Data_Mart]
       FROM DISK = N'F:\ASIGRA\Data_Mart_20230922.bak' WITH NORECOVERY, REPLACE,
   FILE = 1, NOUNLOAD, STATS = 10,
   MOVE 'Data_Mart' TO 'E:\SQL\Data\Data_Mart.mdf'
  , MOVE 'Data_Mart_log' TO 'E:\SQL\Logs\Data_Mart_log.ldf' --, MOVE N ''

  SELECT GETDATE()

  DECLARE @fileName VARCHAR(90)
, @db_name VARCHAR(50)
, @fileDate VARCHAR(20)
, @description VARCHAR(50)



BACKUP DATABASE @db_name 
       TO DISK = @fileName
       WITH DESCRIPTION = @description,
       NOFORMAT, INIT,
       SKIP, NOREWIND, NOUNLOAD, STATS = 5, RETAINDAYS = 1;
GO


--'D:\SQL\Data\Data_Mart.mdf'
--'D:\SQL\Logs\Data_Mart_log.ldf'
/* Running the above query you should see the following in Messages
90 percent processed.
100 percent processed.
Processed 14144 pages for database 'NDI_VISCE_Recovery', file 'NDI_VISCE53' on file 1.
Processed 2 pages for database 'NDI_VISCE_Recovery', file 'NDI_VISCE53_log' on file 1.
RESTORE DATABASE successfully processed 14146 pages in 130.469 seconds (0.847 MB/sec).


NB: DB should have a (Restoring...) after it. Enables you to restore differential and Transaction Logs
*/

GO --Above worked


ALTER DATABASE Data_Mart_Recovery SET SINGLE_USER WITH ROLLBACK IMMEDIAte

--The log or differential backup cannot be restored because no files are ready to rollforward.
RESTORE LOG Data_Mart_Recovery FROM DISK='F:\DB Backups\Staging.TRN' WITH RECOVERY

RESTORE LOG Data_Mart_Recovery FROM DISK='F:\ASIGRA\Data_Mart_20230923.TRN' WITH RECOVERY

ALTER DATABASE [Staging]
SET SINGLE
--This rolls back all uncommitted transactions in the db.
WITH ROLLBACK IMMEDIATE
GO


ALTER DATABASE [Data_Mart]
SET MULTI_USER
--This rolls back all uncommitted transactions in the db.
WITH ROLLBACK IMMEDIATE
GO
/*  If successful you should see messaged like the following:
(Restoring...) should dissapear from the db name
Processed 0 pages for database 'NDI_VISCE_Recovery', file 'NDI_VISCE53' on file 1.
Processed 16037 pages for database 'NDI_VISCE_Recovery', file 'NDI_VISCE53_log' on file 1.
RESTORE LOG successfully processed 16037 pages in 2.601 seconds (48.168 MB/sec).

Now SQLShackAuthor table is viewable as it was missing from full backup.
*/



--Differential Backup
USE Data_Mart
GO
BACKUP DATABASE Data_Mart
TO  DISK = N'F:\DB Backups\CE.bak'
WITH CHECKSUM;
 
 
BACKUP DATABASE Data_Mart
   TO  DISK = N'F:\DB Backups\CE.bak'
   WITH DIFFERENTIAL;
   WITH CHECKSUM;
 
GO

updatestatistics 





/***************************************************
	BACKUP / Restore Database
	RUN EACH STATEMENT SEPARATELY
***************************************************/

/****************************************************/

	BACKUP DATABASE SSISDB --[$(DBName)]
		   TO DISK = N'F:\DB Backups\SSISDB_FULL_20230606.bak'
		   WITH DESCRIPTION = N'SSISDB - Full Database Backup',
		   NOFORMAT, INIT,
		   SKIP, NOREWIND, NOUNLOAD, STATS = 5
	GO

/****************************************************/

	BACKUP LOG SSISDB
	TO DISK = 'F:\DB Backups\SSISDB.TRN' WITH NOFORMAT, NOINIT,  
	NAME = N'LogBackup_SSISDB', SKIP, NOREWIND, NOUNLOAD, COMPRESSION, STATS = 10
	GO

/****************************************************/

	BACKUP DATABASE Staging --[$(DBName)]
		   TO DISK = N'F:\DB Backups\Staging_FULL_20230614.bak'
		   WITH DESCRIPTION = N'Staging - Full Database Backup',
		   NOFORMAT, INIT,
		   SKIP, NOREWIND, NOUNLOAD, STATS = 5
	GO

/****************************************************/

	BACKUP LOG Staging
	TO DISK = 'F:\DB Backups\Staging.TRN' WITH NOFORMAT, NOINIT,  
	NAME = N'LogBackup_Staging', SKIP, NOREWIND, NOUNLOAD, COMPRESSION, STATS = 10
	GO

/****************************************************/

	BACKUP DATABASE Data_Mart --[$(DBName)]
	       TO DISK = N'F:\DB Backups\Data_Mart_FULL_20230614.bak'
	       WITH DESCRIPTION = N'Data_Mart - Full Database Backup',
	       NOFORMAT, INIT,
	       SKIP, NOREWIND, NOUNLOAD, STATS = 5
	GO

/****************************************************/

	BACKUP LOG Data_Mart
	TO DISK = 'F:\DB Backups\Data_Mart.TRN' WITH NOFORMAT, NOINIT,  
	NAME = N'LogBackup_SSISDB', SKIP, NOREWIND, NOUNLOAD, COMPRESSION, STATS = 10
	GO


	/****************************************************/

	BACKUP DATABASE DW_Data --[$(DBName)]
	       TO DISK = N'F:\DB Backups\DW_Data_FULL_20230614.bak'
	       WITH DESCRIPTION = N'Data_Mart - Full Database Backup',
	       NOFORMAT, INIT,
	       SKIP, NOREWIND, NOUNLOAD, STATS = 5
	GO

/****************************************************/

	BACKUP LOG DW_Data
	TO DISK = 'F:\DB Backups\DW_Data.TRN' WITH NOFORMAT, NOINIT,  
	NAME = N'LogBackup_SSISDB', SKIP, NOREWIND, NOUNLOAD, COMPRESSION, STATS = 10
	GO

/************************************* This section to be run only if needing to recover *****************************************/
/*
	NB: Ensure the context for the restore is on the server you want to restore to I.E. DEV / DWH etc.
*/

	/*Running the Below query you should see the following in Messages
	90 percent processed.
	100 percent processed.
	Processed 14144 pages for database 'SSISDB', file 'SSISDB' on file 1.
	Processed 2 pages for database 'Data_Mart', file 'SSISDB_log' on file 1.
	RESTORE DATABASE successfully processed 14146 pages in 130.469 seconds (0.847 MB/sec).*/

	RESTORE DATABASE SSISDB
       FROM DISK = N'F:\DB Backups\SSISDB_FULL_20230606.bak' WITH NORECOVERY, REPLACE,
	FILE = 1, NOUNLOAD, STATS = 10

/*
	NB: DB should have a (Restoring...) after it. Won't be able to expand or view the DB   
	Enables you to restore differential and Transaction Logs
*/

	--Running this will make the DB usable (Restoring... should dissapear)
	RESTORE LOG SSISDB FROM DISK='F:\DB Backups\Data_Mart.TRN' WITH RECOVERY

--NB this one will have to be ran so as to back out the extra snapshots that would have run due to test. 
/****************************************************/

	RESTORE DATABASE DW_Data
       FROM DISK = N'F:\DB Backups\DW_Data_FULL_20230614.bak' WITH NORECOVERY, REPLACE,
	FILE = 1, NOUNLOAD, STATS = 10

/****************************************************/

     RESTORE LOG Data_Mart FROM DISK='F:\DB Backups\DW_Data.TRN' WITH RECOVERY


/****************************************************/

	RESTORE DATABASE Staging
       FROM DISK = N'F:\DB Backups\Staging_FULL_20230614.bak' WITH NORECOVERY, REPLACE,
	FILE = 1, NOUNLOAD, STATS = 10

/****************************************************/

	RESTORE LOG Staging FROM DISK='F:\DB Backups\Staging.TRN' WITH RECOVERY



/****************************************************/

	RESTORE DATABASE SSISDB
       FROM DISK = N'F:\DB Backups\Data_Mart_FULL_20230614.bak' WITH NORECOVERY, REPLACE,
	FILE = 1, NOUNLOAD, STATS = 10

/****************************************************/

     RESTORE LOG Data_Mart FROM DISK='F:\DB Backups\Data_Mart.TRN' WITH RECOVERY

/****************************************************/



--Where are the files stored
USE master;
SELECT 
  name 'Logical Name', 
  physical_name 'File Location'
FROM sys.master_files;

/* Restore Production Data Mart onto Dev Daily */
USE master
ALTER DATABASE Data_Mart  
SET SINGLE_USER
--RECOVERY SIMPLE;  
GO  
--USE master
DECLARE @fileName VARCHAR(90)
		, @db_name VARCHAR(50)
		, @fileDate VARCHAR(20)
		, @description VARCHAR(50)
-- Restore the latest backup in the Asigra Folder
SET @fileName = 'F:\ASIGRA\'; -- change to the relevant path 
SET @db_name = 'Data_Mart';   -- change to the relevant database name 
SET @fileDate = CONVERT(VARCHAR(20), GETDATE() -1 ,112);
SET @fileName = @fileName + @db_name + '_' + RTRIM(@fileDate) + '.bak';
SET @description = N'Data_Mart - Full Database Backup'
RESTORE DATABASE [Data_Mart]
       FROM DISK = @fileName WITH RECOVERY, REPLACE,
   FILE = 1, NOUNLOAD, STATS = 10,
   MOVE 'Data_Mart' TO 'E:\SQL\Data\Data_Mart.mdf'
  , MOVE 'Data_Mart_log' TO 'E:\SQL\Logs\Data_Mart_log.ldf' --, MOVE N ''

-- Reset the database recovery model.  
ALTER DATABASE Data_Mart  
SET RECOVERY FULL;  
GO


--Size of database files
SELECT DB_NAME(database_id) AS database_name, 
    type_desc, 
    name AS FileName, 
    size/128.0 AS CurrentSizeMB
FROM sys.master_files
WHERE database_id > 6 AND type IN (0,1)



--Shink log file
DECLARE @FileName sysname = N'SnowMirrorBI_log';
DECLARE @TargetSize INT = (SELECT 1 + size*8./1024 FROM sys.database_files WHERE name = @FileName);
DECLARE @Factor FLOAT = .999;
 
WHILE @TargetSize > 0
BEGIN
    SET @TargetSize *= @Factor;
    DBCC SHRINKFILE(@FileName, @TargetSize);
    DECLARE @msg VARCHAR(200) = CONCAT('Shrink file completed. Target Size: ', 
         @TargetSize, ' MB. Timestamp: ', CURRENT_TIMESTAMP);
    RAISERROR(@msg, 1, 1) WITH NOWAIT;
    WAITFOR DELAY '00:00:01';
END;
	
--Shrink log file quick and dirty way
USE Data_Mart
ALTER DATABASE Data_Mart  
SET RECOVERY SIMPLE;  
GO  
USE Data_Mart
-- Shrink the truncated log file to 1 MB.  
DBCC SHRINKFILE (Data_Mart_log, 1);  --File name SELECT * FROM sys.database_files; query to get the file name
GO  
-- Reset the database recovery model.  
ALTER DATABASE Data_Mart  
SET RECOVERY FULL;  
GO


USE Staging
-- Shrink the truncated log file to 1 MB.  
DBCC SHRINKFILE (Staging_log, 1);  --File name SELECT * FROM sys.database_files; query to get the file name
GO  

--Shrink Database itself and allow for 10 % free space
DBCC SHRINKDATABASE (Staging, 10);




SELECT name,type_desc,is_disabled, create_date
FROM master.sys.server_principals
WHERE IS_SRVROLEMEMBER ('sysadmin',name) = 1
ORDER BY name




BACKUP DATABASE [SnowMirrorBI] --[$(DBName)]
		FILEGROUP = 'SYS_AUDIT_GROUP'
       TO DISK = N'H:\DB Backups\SnowMirrorBI_SYS_AUDIT_GROUP_2021_firsthalf.bak'
       WITH DESCRIPTION = N'SnowMirrorBI - SYS_AUDIT_GROUP Filegroup Backup 2021 firsthalf',
       NOFORMAT, INIT,
       SKIP, NOREWIND, NOUNLOAD, STATS = 5, COPY_ONLY;


DBCC SHRINKFILE (SnowBI_sys_audit, 1000000);  

TRUNCATE TABLE dbo.sys_audit




--Where are the files stored
USE master;
SELECT 
  name 'Logical Name', 
  physical_name 'File Location'
FROM sys.master_files;

/* Restore Production Data Mart onto Dev Daily */
USE master
ALTER DATABASE SixDG_MIS_DW_Load  
SET SINGLE_USER WITH ROLLBACK IMMEDIATE
--RECOVERY SIMPLE;  
GO  
--USE master
DECLARE @fileName VARCHAR(90)
		, @db_name VARCHAR(50)
		
-- Restore the latest backup in the Asigra Folder
SET @fileName = 'F:\Migration\SixDG_MIS_DW_Load_backup_2024_05_06_224625_4140615.bak'; -- change to the relevant path 

RESTORE DATABASE SixDG_MIS_DW_Load
       FROM DISK = @fileName WITH RECOVERY, REPLACE,
   FILE = 1, NOUNLOAD, STATS = 10,
   MOVE 'SixDG_MIS_DW_Load' TO 'E:\SQL\Data\SixDG_MIS_DW_Load.mdf'
  , MOVE 'SixDG_MIS_DW_Load_log' TO 'E:\SQL\Logs\SixDG_MIS_DW_Load_log.ldf' --, MOVE N ''

  /* Restore Production Data Mart onto Dev Daily */
USE master
ALTER DATABASE SixDG_MIS_DW_Load  
SET MULTI_USER WITH ROLLBACK IMMEDIATE
--RECOVERY SIMPLE;  


/*Requisitioning*/

--Copy only backup to restore to a new DB
BACKUP DATABASE [HRS.MSiteMicro.Requisitioning.Test] --[$(DBName)]
       TO DISK = N'C:\Temp\DBBackups\HRS.MSiteMicro.Requisitioning.Test.bak' -- replace with file location on your local
       WITH DESCRIPTION = N'HRS.MSiteMicro.Requisitioning.Test backup',
       NOFORMAT, INIT,
       SKIP, NOREWIND, NOUNLOAD, STATS = 5, COPY_ONLY;


BACKUP DATABASE [_Maintenance] --[$(DBName)]
       TO DISK = N'C:\Temp\DBBackups\_Maintenance.bak'
       WITH DESCRIPTION = N'_Maintenance backup',
       NOFORMAT, INIT,
       SKIP, NOREWIND, NOUNLOAD, STATS = 5, COPY_ONLY;

	GO 

	/************* Msite New instance Sytnax ***************************/

	BACKUP DATABASE [MSiteStandardMSite] --[$(DBName)]
    TO DISK = N'F:\FullBackup\MSiteStandardMSite.bak' -- replace with file location on your local
    WITH DESCRIPTION = N'MSiteStandardMSite',
    NOFORMAT, INIT,
    SKIP, NOREWIND, NOUNLOAD, STATS = 5;

	--If restoring a new DB, use this command to locate the mdf / ldf files
	RESTORE FILELISTONLY 
	FROM DISK = N'C:\Temp\DBBackups\HRS.MSiteMicro.Requisitioning.Test.bak'	

	RESTORE DATABASE [HRS.MSiteMicro.Requisitioning.FKs]
    FROM DISK =  N'C:\Temp\DBBackups\HRS.MSiteMicro.Requisitioning.Test.bak' WITH RECOVERY
	--Use bottom section for Restoring backup to a new DB - renaming mdf / ldf files
	,FILE = 1, NOUNLOAD, STATS = 10,  
   MOVE 'HRS.MSiteMicro.Requisitioning.Test' TO 'C:\Program Files\Microsoft SQL Server\MSSQL15.MSSQLSERVER\MSSQL\DATA\HRS.MSiteMicro.Requisitioning.FKs.mdf'
  , MOVE 'HRS.MSiteMicro.Requisitioning.Test_log' TO 'C:\Program Files\Microsoft SQL Server\MSSQL15.MSSQLSERVER\MSSQL\DATA\HRS.MSiteMicro.Requisitioning.FKs_log.ldf'
  GO

SELECT 'DROP PROCEDURE [' + SCHEMA_NAME(p.schema_id) + '].[' + p.NAME + '];'
FROM sys.procedures p 
WHERE p.Name LIKE 'usp_BI%'

SELECT ' [' + SCHEMA_NAME(p.schema_id) + '].[' + p.NAME + '];'
FROM sys.procedures p 
WHERE p.Name LIKE 'usp_BI%'

GO 
--More info about backups
DECLARE @db_name VARCHAR(100)
SELECT @db_name = DB_NAME()
-- Get Backup History for required database
SELECT TOP ( 30 ) s.database_name, m.physical_device_name,
Cast(Cast(s.backup_size / 1000000 AS INT) AS VARCHAR(14))
+ ' ' + 'MB' AS bksize,
Cast(Datediff(second, s.backup_start_date, s.backup_finish_date) AS VARCHAR(4))
+ ' ' + 'Seconds' timetaken, s.backup_start_date,
Cast(s.first_lsn AS VARCHAR(50)) AS first_lsn, Cast(s.last_lsn AS VARCHAR(50)) AS last_lsn,
CASE s.[type] WHEN 'D' THEN 'Full'
			WHEN 'I' THEN 'Differential'
			WHEN 'L' THEN 'Transaction Log'
END AS backuptype, s.server_name, s.recovery_model
FROM msdb.dbo.backupset s
INNER JOIN msdb.dbo.backupmediafamily m
ON s.media_set_id = m.media_set_id
WHERE s.database_name = @db_name
and s.[type]='d'
ORDER BY backup_start_date DESC,
backup_finish_date


--Find missing backups
 SELECT @@SERVERNAME AS ServerName,
			'Backups Not Performed Recently' AS Finding,
			d.[name] AS DatabaseName,
			b.user_name as UserName,           
			'Last backed up: ' + COALESCE(CAST(MAX(b.backup_finish_date) AS VARCHAR(25)),'never') AS Details,
			ROW_NUMBER() OVER (PARTITION BY d.[name] ORDER BY MAX(b.backup_finish_date) DESC) rn
    FROM master.sys.databases d
    LEFT OUTER JOIN msdb.dbo.backupset b
        ON d.name COLLATE SQL_Latin1_General_CP1_CI_AS = b.database_name COLLATE SQL_Latin1_General_CP1_CI_AS AND
           b.type = 'D' AND
           b.server_name = SERVERPROPERTY('ServerName')
    WHERE d.database_id <> 2 AND
          d.state NOT IN(1, 6, 10) AND
          d.is_in_standby = 0 AND
          d.source_database_id IS NULL
    GROUP BY d.name,
             b.user_name
	   --HAVING MAX(b.backup_finish_date) <= DATEADD(dd, -7, GETDATE()) OR
    --       MAX(b.backup_finish_date) IS NULL

;with backup_cte as
(
    select
        database_name,
        backup_type =
            case type
                when 'D' then 'database'
                when 'L' then 'log'
                when 'I' then 'differential'
                else 'other'
            end,
        backup_finish_date,
        rownum = 
            row_number() over
            (
                partition by database_name, type 
                order by backup_finish_date desc
            )
    from msdb.dbo.backupset
	where type = 'D'
)
select
    database_name,
    backup_type,
    backup_finish_date
from backup_cte
where rownum = 1

order by database_name;




;with backup_cte as
(
    select
        database_name,
        backup_type =
            case type
                when 'D' then 'database'
                when 'L' then 'log'
                when 'I' then 'differential'
                else 'other'
            end,
        backup_finish_date,
        rownum = 
            row_number() over
            (
                partition by database_name, type 
                order by backup_finish_date desc
            )
    from msdb.dbo.backupset
	where type = 'D'
)
select database_name
    , backup_type
    , SUM(IIF(b.backup_finish_date <= DATEADD(dd, -2, GETDATE()), 1, 0)) AS [metric_value]
from backup_cte b
where rownum = 1
group by database_name, backup_type
order by database_name;


/************************** Temp DB ***************************/

USE tempdb;
GO
EXEC sp_spaceused;

EXEC xp_fixeddrives;

SELECT 
    name AS FileName,
    size/128 AS SizeMB,
    growth/128 AS GrowthMB,
    max_size,
    physical_name
FROM sys.master_files
WHERE database_id = DB_ID('tempdb');

ALTER DATABASE tempdb 
MODIFY FILE (NAME = tempdev, MAXSIZE = UNLIMITED, FILEGROWTH = 1024MB);



/******************** Can log file grow ************************************/

USE staging4bmsite

 ALTER DATABASE staging4bmsite SET RECOVERY SIMPLE
 DBCC SHRINKFILE (staging4bmsite_log, 1)

SELECT 
    name,
    physical_name,
    size/128 AS current_size_MB,
    max_size,                 -- -1 = unlimited
    CASE 
        WHEN max_size = -1 THEN 'Unlimited'
        ELSE CAST(max_size/128 AS VARCHAR(50)) + ' MB'
    END AS max_size_MB,
    growth,
    is_percent_growth
FROM sys.database_files
WHERE type_desc = 'LOG';



--Where are the files stored
USE master;
SELECT 
  name 'Logical Name', 
  physical_name 'File Location'
FROM sys.master_files
ORDER BY name;