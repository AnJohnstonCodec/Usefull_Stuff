
/************************************************************
	Sproc comparison new vs old data sets 
************************************************************/

IF OBJECT_ID('tempdb..#Old') IS NOT NULL DROP TABLE #Old;
IF OBJECT_ID('tempdb..#New') IS NOT NULL DROP TABLE #New;

CREATE TABLE #Old
(
    id int,
    email nvarchar(255) NULL,
    first_name nvarchar(255) NULL,
    last_name nvarchar(255) NULL,
    bio_id int NULL,
    employee_group_id int NULL,
    employee_group_name nvarchar(255) NULL
);

CREATE TABLE #New
(
    id int,
    email nvarchar(255) NULL,
    first_name nvarchar(255) NULL,
    last_name nvarchar(255) NULL,
    bio_id int NULL,
    employee_group_id int NULL,
    employee_group_name nvarchar(255) NULL
);

INSERT INTO #Old
EXEC [Web].[spEmployee_Search_v1]
    @UserID = 'D4242DFE-98C7-4BD7-9633-A647287C3004',
    @SearchText = N'a';

INSERT INTO #New
EXEC [Web].[spEmployee_Search_v1_aj_Nino]
    @UserID = 'D4242DFE-98C7-4BD7-9633-A647287C3004',
    @SearchText = N'a';

SELECT E.id, E.first_name, E.last_name
FROM #New N 
JOIN dbo.Employee E ON E.ID = N.ID 
EXCEPT
SELECT E.id, E.first_name, E.last_name
FROM #Old O 
JOIN dbo.Employee E ON E.ID = O.ID 

SELECT E.id, E.first_name, E.last_name
FROM #Old O 
JOIN dbo.Employee E ON E.ID = O.ID 
EXCEPT
SELECT E.id, E.first_name, E.last_name
FROM #New N 
JOIN dbo.Employee E ON E.ID = N.ID 




/******************************************************************************
	Comparing with custom fields
******************************************************************************/

IF OBJECT_ID('tempdb..#Old') IS NOT NULL DROP TABLE #Old;
IF OBJECT_ID('tempdb..#New') IS NOT NULL DROP TABLE #New;

CREATE TABLE #Old
(
    id int,
    email nvarchar(255) NULL,
    first_name nvarchar(255) NULL,
    last_name nvarchar(255) NULL,
    bio_id int NULL,
    employee_group_id int NULL,
    employee_group_name nvarchar(255) NULL
);

CREATE TABLE #New
(
    id int,
    email nvarchar(255) NULL,
    first_name nvarchar(255) NULL,
    last_name nvarchar(255) NULL,
    bio_id int NULL,
    employee_group_id int NULL,
    employee_group_name nvarchar(255) NULL
);

INSERT INTO #Old
EXEC [Web].[spEmployee_Search_v1]
    @UserID = 'D4242DFE-98C7-4BD7-9633-A647287C3004',
    @SearchText = N'a';

INSERT INTO #New
EXEC [Web].[spEmployee_Search_v1_aj_Nino]
    @UserID = 'D4242DFE-98C7-4BD7-9633-A647287C3004',
    @SearchText = N'a';

--What's in new that's not in old
SELECT 
    E.id, 
    E.first_name, 
    E.last_name,
    Email.email
FROM #New N
JOIN dbo.Employee E 
    ON E.ID = N.ID
OUTER APPLY
(
    SELECT TOP (1) ECF.string_data AS email
    FROM dbo.employee_custom_fields ECF
    WHERE ECF.employee_id = E.id
      AND ECF.custom_field_id = 12
) Email
EXCEPT
SELECT 
    E.id, 
    E.first_name, 
    E.last_name,
    Email.email
FROM #Old O
JOIN dbo.Employee E 
    ON E.ID = O.ID
OUTER APPLY
(
    SELECT TOP (1) ECF.string_data AS email
    FROM dbo.employee_custom_fields ECF
    WHERE ECF.employee_id = E.id
      AND ECF.custom_field_id = 12
) Email;

--What's in Old that's not in New
SELECT 
    E.id, 
    E.first_name, 
    E.last_name,
    Email.email
FROM #Old O
JOIN dbo.Employee E 
    ON E.ID = O.ID
OUTER APPLY
(
    SELECT TOP (1) ECF.string_data AS email
    FROM dbo.employee_custom_fields ECF
    WHERE ECF.employee_id = E.id
      AND ECF.custom_field_id = 12
) Email
EXCEPT
SELECT 
    E.id, 
    E.first_name, 
    E.last_name,
    Email.email
FROM #New N
JOIN dbo.Employee E 
    ON E.ID = N.ID
OUTER APPLY
(
    SELECT TOP (1) ECF.string_data AS email
    FROM dbo.employee_custom_fields ECF
    WHERE ECF.employee_id = E.id
      AND ECF.custom_field_id = 12
) Email; 