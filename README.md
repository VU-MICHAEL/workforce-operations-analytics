# Workforce & Operations Analytics | SQL, Excel & Power BI

**Where should one relief shift go?** Across 24,001 simulated requests, **91%** received a reply within two hours. For Delivery on the last four Monday mornings, the rate was **64%** (199 of 311).

**Trial a four-hour Monday shift from Returns to Delivery.** Keeping two hours in reserve would have allowed three moves, covering **12 of 23 missing hours**. The effect on reply times is untested.

[2-minute video (MP4)](https://github.com/VU-MICHAEL/workforce-operations-analytics/raw/refs/heads/main/docs/Walkthrough.mp4) · [Power BI](powerbi/Workforce.pbix) · [Excel](excel/Operations.xlsx) · [Decision brief](Decision.md)

![Power BI service dashboard showing 2,150 missed deadlines and 236 uncovered hours](images/Service.jpg)

## Skills in action

| Tool | Evidence |
|---|---|
| [SQL Server](docs/Walkthrough.md#sql) | Prevent a 77-fold overcount and rank recurring gaps with window functions |
| [Power Query](docs/Walkthrough.md#power-query) | Combine 13 weekly plans and unpivot AM and PM into 546 blocks |
| [Excel](docs/Walkthrough.md#excel) | Validate XLOOKUP matches, filter a PivotTable and [test staffing scenarios](images/Trial.png) |
| [Power BI](docs/Walkthrough.md#power-bi) | Filter two fact tables through shared dimensions and calculate weighted rates in [DAX](powerbi/Measures.dax) |
| [QA](docs/Walkthrough.md#quality-checks) | Test deadlines and reconcile all 546 blocks across SQL, Excel and Power BI |

[Technical walkthrough](docs/Walkthrough.md) · [Data model](Design.md) · [Setup and tests](docs/Verification.md)
