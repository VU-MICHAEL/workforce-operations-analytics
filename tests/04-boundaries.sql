-- Exercise the production views. Only transactional negative test IDs are inserted.
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
 BEGIN TRAN;
 DECLARE @t datetime2(0)='20260105 15:00',@cut datetime2(0)=(SELECT CutoffUTC FROM audit.Run WHERE Status='Published');
 INSERT ops.Ticket VALUES
 (-101,1,@t,DATEADD(second,7199,@t)),(-102,1,@t,DATEADD(second,7200,@t)),(-103,1,@t,DATEADD(second,7201,@t)),
 (-104,1,DATEADD(hour,-2,@cut),NULL),(-105,1,DATEADD(minute,-60,@cut),@cut);
 IF (SELECT COUNT(*) FROM rpt.Tickets WHERE TicketID BETWEEN -105 AND -101)<>5
 OR EXISTS(SELECT 1 FROM rpt.Tickets WHERE TicketID BETWEEN -105 AND -101 AND
 (Eligible<>IIF(TicketID=-105,0,1) OR Met<>IIF(TicketID IN(-101,-102),1,0)))
 THROW 51031,'SLA boundary failed',1;
 ROLLBACK;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 THROW;
END CATCH;
IF EXISTS(SELECT 1 FROM rpt.Shifts WHERE AgentID=12 AND QueueID<>IIF(WorkDate<'20260216',1,2))
 THROW 51032,'Transfer attribution failed',1;
IF NOT EXISTS(SELECT 1 FROM rpt.Blocks WHERE Received=0 AND Worked>0)
 THROW 51033,'Quiet block dropped',1;
IF NOT EXISTS(SELECT 1 FROM rpt.Priority WHERE WeekNo=13 AND PriorityRank=1 AND QueueName='Delivery issues' AND Flags=4 AND Gap=1380 AND Misses=112)
 THROW 51034,'Unexpected priority',1;
-- A ticket join repeats each worker once per ticket in the same block.
DECLARE @wrong int=(SELECT SUM(s.WorkedMinutes) FROM rpt.Shifts s JOIN rpt.Tickets t ON s.WorkDate=t.WorkDate AND s.QueueID=t.QueueID AND s.BlockID=t.BlockID
 WHERE s.WorkDate='20260330' AND s.QueueID=2 AND s.BlockID=1);
IF @wrong<>143220 OR NOT EXISTS(SELECT 1 FROM rpt.Blocks WHERE WorkDate='20260330' AND QueueName='Delivery issues' AND Period='AM' AND Worked=1860 AND Shortage=540 AND Received=77)
 THROW 51035,'Join regression',1;
SELECT 'SLA, history, quiet period, priority and join tests passed' Result;
