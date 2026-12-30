IF (SELECT COUNT(*) FROM rpt.Blocks)<>546 OR (SELECT SUM(Received) FROM rpt.Blocks)<>(SELECT COUNT(*) FROM ops.Ticket)
 THROW 51020,'Missing block or ticket',1;
IF EXISTS(SELECT 1 FROM ops.Assignment a JOIN ops.Assignment b ON a.AgentID=b.AgentID AND a.AssignmentID<b.AssignmentID AND a.ValidFrom<COALESCE(b.ValidTo,'99991231') AND b.ValidFrom<COALESCE(a.ValidTo,'99991231'))
 THROW 51021,'Assignment overlap',1;
IF EXISTS(SELECT 1 FROM ops.Shift s JOIN ops.Assignment a ON s.AssignmentID=a.AssignmentID WHERE WorkDate<ValidFrom OR WorkDate>=ValidTo)
 THROW 51022,'Invalid assignment',1;
IF EXISTS(SELECT 1 FROM rpt.Blocks WHERE Worked+Lost+OtherLost<>Planned) OR (SELECT SUM(Planned) FROM rpt.Blocks)<>(SELECT SUM(ScheduledMinutes) FROM ops.Shift)
 THROW 51023,'Unbalanced minutes',1;
IF EXISTS(SELECT AgentID,WorkDate,BlockID FROM rpt.Shifts GROUP BY AgentID,WorkDate,BlockID HAVING COUNT(*)>1)
 THROW 51024,'Double booked',1;
