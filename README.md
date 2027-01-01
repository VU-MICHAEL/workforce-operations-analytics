# Workforce & Operations Analytics | SQL, Excel & Power BI

**Where should one relief shift go?** In a simulated service centre, **91%** of requests received a reply within two hours. Delivery reached only **64%** on the last four Monday mornings.

**Pilot a four-hour Monday shift from Returns to Delivery.** With a two-hour reserve, three moves could have covered **12 of 23 missing hours**. Response improvements remain untested.

[Power BI report](powerbi/Workforce.pbix) · [Excel workbook](excel/Operations.xlsx) · [Decision brief](Decision.md) · [SQL scripts](sql) · [Technical walkthrough](docs/Walkthrough.md)

## At a glance

Synthetic records for 36 agents in Kitchener, Ontario · January 5–April 5, 2026

| Scope | Result |
|---|---|
| Service centre | 24,001 requests · 21,851 on time (91.0%) · 2,150 missed deadlines |
| Delivery, last four Monday mornings | 199 of 311 on time (64.0%) · 112 misses |
| Staffing across all queues | 13 weekly plans · 546 blocks · 236 uncovered hours |
| Proposed transfer | 12 hours of potential cover · 11 still short |
| Validation | 7 Excel checks passed · 546 blocks reconciled |

## Power BI · Where did service fall short?

**Only Delivery missed the 90% target.** Its 875 missed deadlines put it at 89.4%, behind Order changes (90.8%) and Returns (92.9%). That made Delivery the first queue to investigate.

[![Service dashboard showing 91% on time, weekly misses and queue comparisons](images/Service.jpg)](images/Service.jpg)

## Power BI · Why did extra hours leave gaps?

Agents worked **17,538 hours** against **14,820 required** (118.3% coverage). Calculating shortages by date, queue and four-hour period revealed gaps that surplus hours elsewhere had masked.

Delivery’s Monday morning service rate was **65.4% across 13 weeks** and **64.0% in weeks 10–13**. [DAX measures](powerbi/Measures.dax) divide total timely replies by eligible requests and flag recurring shortages over four weeks.

[![Staffing dashboard showing 118.3% coverage and the Monday delivery shortage across 13 weeks](images/Staffing.jpg)](images/Staffing.jpg)

## Staffing trial · Can Returns spare an agent?

Over the last four Monday mornings, Delivery needed 160 hours. The team scheduled 144 and worked 137. **Scheduling alone explains 16 of the 23 uncovered hours.**

Move an agent only if Delivery lacks at least four hours and Returns has six to spare. On March 16, Returns had only four.

| Returns reserve | Eligible Mondays | Hours covered | Gap left |
|---|---:|---:|---:|
| 0 hours | 4 | 16 | 7 |
| **2 hours** | **3** | **12** | **11** |
| 4 hours | 1 | 4 | 19 |

[SQL calculation](sql/04-staffing-trial.sql#L31-L45) · Change **Trial!B4** in [Excel](excel/Operations.xlsx) to compare reserves.

[![Excel staffing scenario showing which three Mondays qualify with a two-hour reserve](images/Trial.png)](images/Trial.png)

**No transfer took place.** The simulator generates delays independently of attendance. For a pilot, confirm a trained agent is free from 08:00 to noon and monitor both queues’ response times and backlogs.

## SQL Server · Preventing a 77-fold overcount

Joining nine shifts to 77 tickets repeated each shift 77 times, hiding a nine-hour gap. The [reporting views](sql/03-report.sql#L27-L35) group each source first. A left join keeps blocks with no tickets.

```sql
WITH requests AS (
 SELECT WorkDate,QueueID,BlockID,COUNT(*) Received,
        SUM(Eligible) Eligible,SUM(Met) Met
 FROM rpt.Tickets
 GROUP BY WorkDate,QueueID,BlockID
)
```

| March 30 · Delivery AM | Worked minutes |
|---|---:|
| Raw join in the [regression test](tests/04-boundaries.sql) | 143,220 |
| [Correct block total](data/Blocks.csv) | 1,860 of 2,400 required |

[Window functions](sql/03-report.sql#L37-L44) rank recurring gaps. Monday morning Delivery ranked first in [nine of ten reviews](data/Priority.csv).

## Power Query · From weekly plans to staffing blocks

The [M query](scripts/excel.ps1#L46-L47) combined 13 files, unpivoted AM and PM into rows, converted minutes to integers and built a date–queue–period key. One [January 5 entry](data/planner/week-1.csv) became two Delivery records with 2,400 and 1,740 required minutes.

[![Power Query output with separate AM and PM rows and a lookup key for each block](images/Planner.png)](images/Planner.png)

## Excel · Checking the workload

[Excel formulas](scripts/excel.ps1#L57-L71) use COUNTIF to check for a unique match, XLOOKUP to retrieve required minutes and SUMIFS to total hours. The PivotTable shows Delivery accounted for **129 of 236 uncovered hours** (7,740 of 14,160 minutes).

[![Excel PivotTable comparing request counts and staffing minutes by queue and period](images/Pivot.png)](images/Pivot.png)

## Quality checks

Seven checks cover key and time mismatches, planner rows, reply timestamps, request counts, misses, uncovered minutes and weekly totals. A one-minute planner edit triggered **CHECK** in a disposable test session.

[![Excel audit with zero discrepancies and seven passing checks](images/Checks.png)](images/Checks.png)

[Boundary tests](tests/04-boundaries.sql) confirmed that 120 minutes passes and 120 minutes plus one second fails. Excel and Power BI matched SQL across all 546 blocks. [Verification and setup](docs/Verification.md)

## Workflow and skills

```mermaid
flowchart TD
    A[Synthetic workforce and ticket data] --> B[SQL Server tables and views]
    B --> C[CSV exports and planner files]
    C --> D[Power Query in Excel]
    C --> E[Power Query in Power BI]
    D --> F[PivotTable and staffing trial]
    E --> G[DAX and interactive reports]
```

Excel and Power BI include the data. Refresh reloads the packaged snapshot without a live SQL connection.

| Skill | Implementation |
|---|---|
| SQL and data modelling | [Relational schema](sql/01-schema.sql), CTEs, joins and [shared reporting dimensions](Design.md) |
| Power Query and Excel | [Planner cleanup](scripts/excel.ps1#L46-L47), lookup checks, PivotTables and scenario testing |
| Power BI and DAX | [Interactive report](powerbi/Workforce.pbip), weighted rates and rolling flags |
| Data validation | [Independent checks](tests/verify.cjs) of shifts, deadlines and model inputs |
| Workforce planning and reporting | [Management brief](Decision.md) with reserve options and pilot criteria |

**Source data** · [Plans](data/planner) · [Shifts](data/Shifts.csv) · [Tickets](data/Tickets.csv) · [Coverage](data/Coverage.csv) · [Staffing blocks](data/Blocks.csv)
