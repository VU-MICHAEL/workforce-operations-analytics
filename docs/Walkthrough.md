# Technical walkthrough

[Decision brief](../Decision.md) · [Back to overview](../README.md)

**The question.** Could one shift help Monday delivery coverage without leaving Returns short? The simulation spans 36 agents, 4,680 shifts and 24,001 requests from January 5 to April 5, 2026.

## SQL

**Count worked time once.** On March 30, nine Delivery shifts and 77 tickets shared a morning block. Joining the raw rows would repeat each shift 77 times. [Group staffing](../sql/03-report.sql#L10-L17) and [tickets](../sql/03-report.sql#L27-L35) separately before joining.

```sql
SELECT WorkDate, QueueID, BlockID, SUM(WorkedMinutes) AS Worked
FROM rpt.Shifts
GROUP BY WorkDate, QueueID, BlockID;
```

That morning had **31 hours worked against 40 required**. The [regression test](../tests/04-boundaries.sql) catches the incorrect total of 143,220 minutes.

**Find recurring gaps.** [Compare each block with its three previous weeks](../sql/03-report.sql#L37-L44). The complete staffing grid keeps quiet weeks in the calculation.

```sql
SELECT WeekNo, QueueName, WeekdayLabel, Period,
       SUM(Flag) OVER (
           PARTITION BY QueueName, WeekdayLabel, Period
           ORDER BY WeekNo ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
       ) AS Flags
FROM rpt.Blocks;
```

A flag requires a shortage, at least 20 eligible requests and a reply rate below 90%. Groups need two flags to qualify. Monday Delivery ranked first in [nine of ten reviews](../data/Priority.csv).

## Power Query

**Reshape the planner.** One [January 5 row](../data/planner/week-1.csv) has 2,400 AM minutes and 1,740 PM minutes. [The M query](../scripts/excel.ps1#L46-L47) combines 13 files, splits those columns into separate rows and assigns a lookup key.

```powerquery
Table.Unpivot(Source, {"AM","PM"}, "Period", "Minutes")
```

![Planner output showing separate AM and PM rows with the queue, minutes and lookup key](../images/Planner.png)

## Excel

**Check the key and calculate the gap.** The [Blocks formulas](../scripts/excel.ps1#L57-L63) flag missing and duplicate matches. A surplus in another shift cannot cancel a shortage.

```excel
=COUNTIF(tPlanner[LookupKey],[@KeyText])
=XLOOKUP([@KeyText],tPlanner[LookupKey],tPlanner[Minutes],-1)
=MAX(0,[@PlanMinutes]-[@Worked])
```

**Compare queues.** Filter WeekNo in the [Workload PivotTable](../scripts/excel.ps1#L107-L115). Delivery accounts for 7,740 of the centre’s 14,160 uncovered minutes.

![Workload PivotTable with AM and PM breakdowns by queue](../images/Pivot.png)

## Power BI

**Reproduce 64%.** In [Coverage & exceptions](../powerbi/Workforce.pbix), select **Delivery issues → AM → weeks 10–13**. Read the Monday row. The preview below shows the unfiltered starting point.

![Power BI staffing dashboard with queue, week and intake slicers](../images/Staffing.jpg)

**Weight by ticket count.** [DAX](../powerbi/Measures.dax) divides 199 timely replies by 311 eligible requests. Each ticket carries equal weight even when weekly volumes differ.

```dax
Service rate = DIVIDE([On time], [Eligible requests])
```

## Quality checks

**Test a bad input.** In a read-only test session, adding one minute to the planner changed the first audit result to CHECK. The saved workbook retains the verified values. [Run the same test](../scripts/check-excel.ps1).

![Excel Audit sheet with seven passing checks and zero discrepancies](../images/Checks.png)

## Staffing trial

**Change the reserve.** Try 0, 2 and 4 hours in [Trial!B4](../excel/Operations.xlsx). The [SQL comparison](../sql/04-staffing-trial.sql#L31-L45) applies the same rule to each Monday before summing.

```sql
CASE WHEN f.DeliveryGap >= @ShiftMinutes
      AND f.ReturnsSpare >= @ShiftMinutes + v.ReserveHours * 60
     THEN @ShiftMinutes ELSE 0 END AS MoveMinutes
```

![Excel trial with a two-hour reserve and three eligible moves](../images/Trial.png)

**Make the decision.** With two hours protected, March 16 no longer qualifies. The other three moves could cover 12 hours, leaving 11. Check the roster, training and backlog before the [pilot](../Decision.md). The simulation models weekday delays independently of staffing, so it cannot predict a service improvement.
