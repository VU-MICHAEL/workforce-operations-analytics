-- The release is immutable. A repeat build checks it instead of removing data.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF EXISTS(SELECT 1 FROM audit.Run WHERE Status='Published' AND GeneratorVersion='1.1') RETURN;
IF EXISTS(SELECT 1 FROM audit.Run WHERE Status='Published') THROW 51010,'Another release exists',1;
DECLARE @seed int=709, @start date='20260105';
INSERT audit.Run(Seed,GeneratorVersion,CutoffUTC,Status) VALUES(@seed,'1.1','20260406 04:00','Loading');
DECLARE @run int=SCOPE_IDENTITY();
BEGIN TRY
BEGIN TRAN;
INSERT ops.Queue VALUES(1,'ORD','Order changes'),(2,'DLV','Delivery issues'),(3,'RET','Returns');
INSERT ops.Block VALUES(1,'08:00','12:00'),(2,'12:00','16:00');
INSERT ops.Agent SELECT value,CONCAT('A',100+value) FROM GENERATE_SERIES(1,36);
INSERT ops.Assignment
SELECT AgentID,AgentID,1+(AgentID-1)/12,@start,IIF(AgentID IN(12,13),CAST('20260216' AS date),NULL) FROM ops.Agent
UNION ALL SELECT 37,12,2,'20260216',NULL UNION ALL SELECT 38,13,1,'20260216',NULL;
SELECT value d,value%7 wd,DATEADD(day,value,@start) dt INTO #days FROM GENERATE_SERIES(0,90);
-- Five days per person. Rotating rest days are offset within each team.
INSERT ops.Shift
SELECT (d*40+AgentID)*10+BlockID,AssignmentID,dt,BlockID,240
FROM #days CROSS JOIN ops.Assignment CROSS JOIN ops.Block
WHERE dt>=ValidFrom AND (ValidTo IS NULL OR dt<ValidTo) AND (wd+AgentID)%7<5;
WITH x AS (
 SELECT s.ShiftID,ABS(CAST(CHECKSUM(@seed,a.AgentID,s.WorkDate) AS bigint))%100 r,
 ABS(CAST(CHECKSUM(s.ShiftID,@seed,123) AS bigint))%13 t
 FROM ops.Shift s JOIN ops.Assignment a ON a.AssignmentID=s.AssignmentID
)
INSERT ops.Attendance
SELECT ShiftID,240-u-o,u,o FROM x
CROSS APPLY(VALUES(CASE WHEN r<4 THEN 240 WHEN r<8 THEN 60 ELSE 0 END,IIF(r>=8 AND t=0,60,0))) v(u,o);
-- Planner expects a Monday delivery surge. Weekends have lighter demand.
INSERT ops.Requirement
SELECT dt,QueueID,BlockID,
CASE WHEN wd=0 AND QueueID=2 AND BlockID=1 THEN 2400
 WHEN wd>=5 THEN 1320 WHEN wd=0 AND QueueID=3 THEN 1440
 WHEN wd=4 AND QueueID=1 AND BlockID=2 THEN 2040 ELSE 1740 END
FROM #days CROSS JOIN ops.Queue CROSS JOIN ops.Block;
WITH intake AS(
 SELECT d,wd,dt,q.QueueID q,b.BlockID b,n.value seq,
 ((d*4+q.QueueID)*3+b.BlockID)*100+n.value id
 FROM #days CROSS JOIN ops.Queue q CROSS JOIN ops.Block b CROSS JOIN GENERATE_SERIES(1,90) n
 WHERE n.value<=CASE WHEN d=6 AND q.QueueID=3 AND b.BlockID=2 THEN 0
 WHEN wd=0 AND q.QueueID=2 AND b.BlockID=1 THEN 71 WHEN wd>=5 THEN 18 ELSE 39 END
 + CASE WHEN d=6 AND q.QueueID=3 AND b.BlockID=2 THEN 0 ELSE ABS(CAST(CHECKSUM(d,q.QueueID,b.BlockID,@seed) AS bigint))%14 + CONVERT(int,ABS(SIN(d*37+q.QueueID*17+b.BlockID*47+@seed))*6) END
), draws AS(
 SELECT *,ABS(CAST(CHECKSUM(id,@seed,12) AS bigint))%14400 offsetSec,
 ABS(CAST(CHECKSUM(@seed,id,33) AS bigint))%1000 draw,
 ABS(CAST(CHECKSUM(77,id,@seed) AS bigint))%95 lagMin FROM intake
)
INSERT ops.Ticket
SELECT id,q,t,
 CASE WHEN draw<9 THEN NULL ELSE DATEADD(minute,lagMin+CASE WHEN draw<67 THEN 125
 WHEN wd=0 AND q=2 AND b=1 THEN 55 WHEN wd=3 AND q=1 AND b=2 THEN 46 ELSE 12 END,t) END
FROM draws CROSS APPLY(VALUES(CONVERT(datetime2(0),DATEADD(second,offsetSec,DATEADD(hour,4+4*b,CAST(dt AS datetime2))) AT TIME ZONE 'Eastern Standard Time' AT TIME ZONE 'UTC'))) v(t);
IF EXISTS(SELECT 1 FROM ops.Shift s LEFT JOIN ops.Attendance a ON s.ShiftID=a.ShiftID WHERE a.ShiftID IS NULL OR ScheduledMinutes<>WorkedMinutes+UnplannedMinutes+OtherLostMinutes)
 THROW 51011,'Time reconciliation failed',1;
UPDATE audit.Run SET Status='Published',InputCount=(SELECT COUNT(*) FROM ops.Shift)+(SELECT COUNT(*) FROM ops.Ticket)+(SELECT COUNT(*) FROM ops.Requirement) WHERE RunID=@run;
COMMIT;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 UPDATE audit.Run SET Status='Failed',RejectCount=1 WHERE RunID=@run;
 INSERT staging.Reject(RunID,Entity,SourceKey,RuleCode,Reason) VALUES(@run,'Batch','1.1',ERROR_NUMBER(),LEFT(ERROR_MESSAGE(),400));
 THROW;
END CATCH;
