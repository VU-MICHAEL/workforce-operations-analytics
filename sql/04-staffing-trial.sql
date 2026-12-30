-- Can a four-hour move close part of the gap without creating another?
-- Run in WorkforceOperations after 03-report.sql. Units below are minutes.
DECLARE @AnchorWeek int = 13, @ShiftMinutes int = 240;
DECLARE @LastFour TABLE (
    WorkDate date PRIMARY KEY,
    DeliveryGap int,
    ReturnsSpare int,
    Eligible int,
    Met int
);

-- Use delivered hours to stress-test the decision against actual attendance.
INSERT @LastFour
SELECT d.WorkDate, d.Shortage, GREATEST(r.Worked - r.Required, 0),
       d.Eligible, d.Met
FROM rpt.Blocks AS d
JOIN rpt.Blocks AS r
  ON r.WorkDate = d.WorkDate
 AND r.Period = d.Period
 AND r.QueueName = 'Returns'
WHERE d.QueueName = 'Delivery issues'
  AND d.Period = 'AM' AND d.WeekdayLabel = '1 Mon'
  AND d.WeekNo BETWEEN @AnchorWeek - 3 AND @AnchorWeek;

IF (SELECT COUNT(*) FROM @LastFour) <> 4
    THROW 51110, 'Incomplete comparison window', 1;

SELECT WorkDate, DeliveryGap, ReturnsSpare, Eligible, Met
FROM @LastFour ORDER BY WorkDate;

-- Only whole shifts qualify. Aggregate the individual dates after testing feasibility.
WITH options AS (
    SELECT f.*, v.ReserveHours,
           CASE WHEN f.DeliveryGap >= @ShiftMinutes
                 AND f.ReturnsSpare >= @ShiftMinutes + v.ReserveHours * 60
                THEN @ShiftMinutes ELSE 0 END AS MoveMinutes
    FROM @LastFour AS f
    CROSS JOIN (VALUES (0), (2), (4), (10)) AS v(ReserveHours)
)
SELECT ReserveHours, SUM(MoveMinutes) / @ShiftMinutes AS FeasibleMondays,
       SUM(MoveMinutes) / 60.0 AS ReliefHours,
       SUM(DeliveryGap - MoveMinutes) / 60.0 AS HoursStillShort,
       CAST(SUM(Met) * 100.0 / NULLIF(SUM(Eligible), 0) AS decimal(5,1)) AS ObservedServicePct
FROM options
GROUP BY ReserveHours ORDER BY ReserveHours;
