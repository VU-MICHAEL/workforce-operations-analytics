# Release 1.1 · QA record

The test evidence below covers the synthetic snapshot. No external stakeholder acceptance or production deployment is claimed.

| Requirement | Evidence and observed result |
|---|---|
| B1 · Shortfall | The 546 SQL blocks total 14,160 uncovered minutes. Excel reconstructed 236 hours from unpivoted plan minutes and worked time. DAX returned 236. |
| B2 · Service | [Boundary tests](../tests/04-boundaries.sql) passed at 119:59, 120:00 and 120:01. An unanswered case due at cutoff failed and an early response to a later-due ticket was excluded. All 24,001 simulated requests were eligible. |
| B3 · History | [Release tests](../tests/03-release.sql) passed. No overlapping assignments or double bookings. Agent 12 transfers on 16 February. The replay matched all eight source tables in both directions. |
| B4 · Incident | The deliberate bad join below inflated worked minutes by 77 times. The reporting views and regression checks use the correct grain. |
| B5 · Reconciliation | 24,001 requests, 21,851 on time, 2,150 misses. Excel refreshed the three M queries, passed all seven sheet checks and matched 546 keys. DAX matched 546 keys and six components per key. |
| B6 · Decision | The last complete week ranks Monday delivery mornings first. Four qualifying occurrences, 1,380 uncovered minutes, 112 misses. [Recommendation and follow-up](../Decision.md). |

## A hidden shortage

A demonstration query joins raw ticket and shift rows for Delivery issues on 30 March AM using date, queue and block. Nine shifts meet 77 requests, creating 693 rows. Summing worked time yields 143,220 minutes, hiding a staffing problem. The legitimate supply is 1,860 minutes against 2,400 required. There is a nine-hour gap.

Reproduce with [the transaction-safe regression test](../tests/04-boundaries.sql). The reporting owner aggregates staffing and tickets separately in [rpt.Blocks](../sql/03-report.sql) before matching the keys. The Power BI model uses shared dimensions and separate facts. A distinct sum of minutes would incorrectly collapse two agents with identical shifts. Investigate source attendance with HR only when the raw shift balance itself fails.

## Rebuild and verify

The standalone workbook and PBIX include their data. The commands below are for reproducing the analysis in a working copy. Rebuilding replaces generated files. Close the desktop applications first.

### 1. Check the exports without Microsoft software

With Node.js 20 or newer, run `node tests/verify.cjs` in the repository root. No package installation is required. The [independent check](../tests/verify.cjs) reconstructs Toronto intake dates from UTC, recomputes eligibility and reply status, validates assignments and time balances, and compares all 546 groups, 20 ranking entries, four reserve settings and five model inputs. This verifies the semantic model's embedded inputs. Actual DAX execution is covered separately below.

### 2. Recreate the SQL layer

Use PowerShell 7 on Windows, a local SQL Server 2025 Developer default instance, Windows authentication and permission to create a development database. Use a dedicated instance where WorkforceOperations is unused. Run from the root.

~~~powershell
./scripts/build.ps1
./scripts/replay.ps1
node tests/verify.cjs
~~~

The [build](../scripts/build.ps1) creates WorkforceOperations, checks the schema and constraints, generates the data, rebuilds views, runs release and boundary tests, and writes CSVs. Rerunning skips the seed when release 1.1 is already published. The [replay](../scripts/replay.ps1) compares all eight tables in both directions using EXCEPT inside a rolled-back transaction. Both checks passed locally.

Open [04-staffing-trial.sql](../sql/04-staffing-trial.sql) in SSMS against WorkforceOperations to inspect the four Mondays and compare reserve settings. The query is read-only against the reporting views.

### 3. Build Power BI and Excel

~~~powershell
node scripts/powerbi.cjs
./scripts/excel.ps1
./scripts/check-excel.ps1
~~~

The Node script writes the [PBIP project](../powerbi/Workforce.pbip) and model from the ordered CSVs. Open it in Power BI Desktop and select Refresh on first use. Save As a PBIX after checking the report. The PBIX is a separate desktop export and is not overwritten by the Node command.

The Excel builder uses the included layout workbook, the generated model and desktop Microsoft 365 Excel. Power Query loads three embedded sources, including 13 weekly planner files. The workbook uses XLOOKUP and COUNTIF for key checks, SUMIFS for rollups and a PivotTable for weekly review. The [Excel check](../scripts/check-excel.ps1) refreshes a read-only session and compares every block with the exports. A one-minute change triggered CHECK and was discarded. Four reserve inputs (0, 2, 4 and 10) produced 16, 12, 4 and 0 hours of relief respectively in both Excel and SQL.

### 4. Verify a running Power BI model

With the report open and refreshed, run `./scripts/check-model.ps1 -Port PORT` using its Desktop Analysis Services port. The script expects the ADOMD library in the default SSMS 22 installation directory. The Microsoft Store edition writes the session port to Data/msmdsrv.port.txt under the active AnalysisServicesWorkspaces directory. Choose the workspace for this report. The port changes when Desktop restarts.

The Desktop check matched all 546 groups for intake, eligibility, on-time replies, worked minutes, shortage and flag. The revised workbook and decision scenario use the same underlying dataset. No DAX or PBIX changes were required.

## Scope

All reporting inputs are packaged snapshots. Refresh replays the release without live credentials. New source data requires rebuilding the packages. The tests, examples and written findings target release 1.1. No production integration, stakeholder sign-off or real service improvement is claimed.


