/**************************************************
	Advanced Audit queries
*************************************************/

use [mclhmsite]
go

select R.RoleName, COUNT(1)
from dbo.audit a
JOIN DBO.[Roles] R ON R.[RoleId] = left(trim(replace(a.[message],'Role ','')),36)
join dbo.[Users] u on u.[Userid] = right(rtrim(a.[message]),36)
where a.[event_date_time_utc] > '20251028 08:00:00'
and a.[employee_id] is null
and a.message not like 'logged out%'
and a.message not like 'logged in%'
and a.message not like 'viewed report%'
and a.message not like 'exported report%'
and a.message not like 'failed login%'
and a.message not like 'file (%'
and a.message not like 'sms %'
and a.message like 'Role %'
GROUP BY R.RoleName
ORDER BY 2 DESC

select u.[UserName], COUNT(1)
from dbo.audit a
JOIN DBO.[Roles] R ON R.[RoleId] = left(trim(replace(a.[message],'Role ','')),36)
join dbo.[Users] u on u.[UserId] = right(rtrim(a.[message]),36)
where a.[event_date_time_utc] > '20251028 08:00:00'
and a.[employee_id] is null
and a.message not like 'logged out%'
and a.message not like 'logged in%'
and a.message not like 'viewed report%'
and a.message not like 'exported report%'
and a.message not like 'failed login%'
and a.message not like 'file (%'
and a.message not like 'sms %'
and a.message like 'Role %'
GROUP BY u.[UserName]
ORDER BY 2 DESC


select R.RoleName, u.[UserName]
from dbo.audit a
JOIN DBO.[Roles] R ON R.[RoleId] = left(trim(replace(a.[message],'Role ','')),36)
join dbo.[Users] u on u.[Userid] = right(rtrim(a.[message]),36)
where a.[event_date_time_utc] > '20251028 08:00:00'
and a.[employee_id] is null
and a.message not like 'logged out%'
and a.message not like 'logged in%'
and a.message not like 'viewed report%'
and a.message not like 'exported report%'
and a.message not like 'failed login%'
and a.message not like 'file (%'
and a.message not like 'sms %'
and a.message like 'Role %'
ORDER BY 2 DESC

select a.[message], rtrim(replace(left(a.[message],42),'Role ','')), right(rtrim(a.[message]),36)
from dbo.audit a
where a.[event_date_time_utc] > '20251028 08:00:00'
and a.[employee_id] is null
and a.message not like 'logged out%'
and a.message not like 'logged in%'
and a.message not like 'viewed report%'
and a.message not like 'exported report%'
and a.message not like 'failed login%'
and a.message not like 'file (%'
and a.message not like 'sms %'
and a.message like 'Role %'