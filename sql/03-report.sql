CREATE OR ALTER VIEW rpt.Calendar AS
SELECT DISTINCT WorkDate, DATEDIFF(day,'20260105',WorkDate)/7+1 WeekNo,
 CHOOSE(DATEDIFF(day,'20260105',WorkDate)%7+1,'1 Mon','2 Tue','3 Wed','4 Thu','5 Fri','6 Sat','7 Sun') WeekdayLabel
FROM ops.Requirement;
GO
CREATE OR ALTER VIEW rpt.Shifts AS
SELECT s.ShiftID,s.WorkDate,s.BlockID,a.AgentID,a.QueueID,s.ScheduledMinutes,t.WorkedMinutes,t.UnplannedMinutes,t.OtherLostMinutes
FROM ops.Shift s JOIN ops.Assignment a ON s.AssignmentID=a.AssignmentID JOIN ops.Attendance t ON s.ShiftID=t.ShiftID;
GO
CREATE OR ALTER VIEW rpt.Coverage AS
WITH staff AS (
 SELECT WorkDate,QueueID,BlockID,SUM(ScheduledMinutes) Planned,SUM(WorkedMinutes) Worked,SUM(UnplannedMinutes) Lost,SUM(OtherLostMinutes) OtherLost
 FROM rpt.Shifts GROUP BY WorkDate,QueueID,BlockID
)
SELECT r.WorkDate,r.QueueID,r.BlockID,RequiredMinutes Required,COALESCE(Planned,0) Planned,COALESCE(Worked,0) Worked,COALESCE(Lost,0) Lost,COALESCE(OtherLost,0) OtherLost,
 GREATEST(0,RequiredMinutes-COALESCE(Worked,0)) Shortage
FROM ops.Requirement r LEFT JOIN staff s ON r.WorkDate=s.WorkDate AND r.QueueID=s.QueueID AND r.BlockID=s.BlockID;
GO
CREATE OR ALTER VIEW rpt.Tickets AS
SELECT TicketID,QueueID,CAST(localTime AS date) WorkDate,IIF(DATEPART(hour,localTime)<12,1,2) BlockID,
 OpenedUTC,FirstHumanResponseUTC, IIF(due<=CutoffUTC,1,0) Eligible,
 IIF(due<=CutoffUTC AND FirstHumanResponseUTC<=due,1,0) Met
FROM ops.Ticket CROSS JOIN audit.Run
CROSS APPLY(VALUES(OpenedUTC AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time',DATEADD(minute,120,OpenedUTC))) v(localTime,due)
WHERE Status='Published' AND OpenedUTC<CutoffUTC;
GO
CREATE OR ALTER VIEW rpt.Blocks AS
WITH requests AS (
 SELECT WorkDate,QueueID,BlockID,COUNT(*) Received,SUM(Eligible) Eligible,SUM(Met) Met FROM rpt.Tickets GROUP BY WorkDate,QueueID,BlockID
)
SELECT c.WorkDate,d.WeekNo,d.WeekdayLabel,q.QueueName,IIF(c.BlockID=1,'AM','PM') Period,
 c.Required,c.Planned,c.Worked,c.Lost,c.OtherLost,c.Shortage,COALESCE(Received,0) Received,COALESCE(Eligible,0) Eligible,COALESCE(Met,0) Met,
 IIF(Shortage>0 AND Eligible>=20 AND Met*10<9*Eligible,1,0) Flag
FROM rpt.Coverage c JOIN rpt.Calendar d ON c.WorkDate=d.WorkDate JOIN ops.Queue q ON c.QueueID=q.QueueID
LEFT JOIN requests r ON c.WorkDate=r.WorkDate AND c.QueueID=r.QueueID AND c.BlockID=r.BlockID;
GO
CREATE OR ALTER VIEW rpt.Priority AS
WITH history AS(
 SELECT *,SUM(Flag) OVER w Flags,SUM(Shortage) OVER w Gap,SUM(Eligible-Met) OVER w Misses
 FROM rpt.Blocks WINDOW w AS (PARTITION BY QueueName,WeekdayLabel,Period ORDER BY WeekNo ROWS BETWEEN 3 PRECEDING AND CURRENT ROW)
)
SELECT WeekNo,QueueName,WeekdayLabel,Period,Flags,Gap,Misses,
 ROW_NUMBER() OVER(PARTITION BY WeekNo ORDER BY Gap DESC,Misses DESC,QueueName,WeekdayLabel,Period) PriorityRank
FROM history WHERE Flags>=2 AND WeekNo>=4;
