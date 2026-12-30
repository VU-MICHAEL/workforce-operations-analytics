# Workforce & Operations Analytics | SQL, Excel & Power BI

A fictional Kitchener service centre answered **91.0%** of requests within two hours. On the last four Monday mornings, delivery issues received an on-time reply just **64.0%** of the time.

**Recommended trial.** Test moving one trained Returns agent to Delivery for four hours on Monday morning. Keep two hours of spare capacity in Returns. That rule would have covered **12 of 23 missing hours** across the four mornings. The effect on response times remains unknown.

[Management brief](Decision.md) · [Excel trial](excel/Operations.xlsx) · [Power BI dashboard](powerbi/Workforce.pbix) · [SQL comparison](sql/04-staffing-trial.sql) · [Test evidence](docs/Verification.md)

![Power BI view of first responses, weekly misses and staffing shortfalls](images/Service.jpg)

## Where the shortage comes from

The synthetic dataset covers 36 agents, 24,001 requests and 4,680 half-day shifts from January 5 through April 5, 2026. The centre supplied 17,538 hours against a requirement of 14,820. Yet **236 hours went uncovered**. Extra staff in a different queue or later shift cannot retroactively answer a request.

| Queue | Requests | On time | Within two hours | Uncovered hours |
|---|---:|---:|---:|---:|
| Delivery issues | 8,292 | 7,417 | 89.4% | 129 |
| Order changes | 7,865 | 7,144 | 90.8% | 100 |
| Returns | 7,844 | 7,290 | 92.9% | 7 |
| **Centre** | **24,001** | **21,851** | **91.0%** | **236** |

On the last four Monday mornings, Delivery needed 160 hours. The schedule supplied 144, and agents worked 137. **Sixteen of the 23 missing hours were already absent from the schedule.** Even perfect attendance would have left a gap.

## How much capacity can Returns spare?

Change the highlighted cell **Trial!B4** in [Excel](excel/Operations.xlsx). A four-hour move qualifies only when Delivery needs all four hours and Returns keeps the chosen reserve. On March 16, Returns had exactly four hours to spare. A zero-reserve rule would have left no margin for another absence.

![Excel trial showing the two-hour reserve and three feasible transfers](images/Trial.png)

The [staffing query](sql/04-staffing-trial.sql) independently evaluates the same options. The reserve is a planning assumption. The simulator deliberately introduces weekday pressure and calculates response delays independently of attendance. This exercise estimates available hours, with no claim of realized savings or faster replies.

## How the numbers were checked

- **SQL Server** stores effective-dated assignments and shift-level attendance. [Window functions](sql/03-report.sql) rank recurring gaps without dropping quiet periods.
- **Power Query and Excel** combine 13 planner files, unpivot AM and PM, and check a unique match for each of 546 blocks. The workbook includes a weekly PivotTable, timestamp checks and a [tested discrepancy alert](docs/Verification.md).
- **Power BI** uses separate ticket and staffing facts with shared date, period and queue filters. This avoids [a join that overstated labour by a factor of 77](docs/Verification.md#a-hidden-shortage). [DAX measures](powerbi/Measures.dax) calculate rates from totals.
- **Reproducibility.** Run `node tests/verify.cjs` with Node.js 20 or later. No packages, account, database or Office installation are needed for this check. It reconstructs every block from the exports and checks all five embedded model tables.

![Power BI coverage report with weekday gaps, weekly staffing and recurring exceptions](images/Staffing.jpg)

## Explore or rebuild

Download the repository ZIP and extract it before opening the Excel or Power BI files. Both carry the simulated data. Refresh reloads the embedded snapshot. To reproduce the 64.0% result in Power BI, choose **Coverage & exceptions**, select Delivery issues, AM and weeks 10–13, then read the Monday row. The four-week count uses the latest selected week as its endpoint.

[Data model and KPI definitions](Design.md) · [Build and validation instructions](docs/Verification.md) · [Ranked exceptions](data/Priority.csv) · [Block-level data](data/Blocks.csv) · [Power BI project](powerbi/Workforce.pbip)

