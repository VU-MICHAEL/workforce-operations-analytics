# Data model and operating rules

[Overview](README.md) · [Decision brief](Decision.md) · [Tests and setup](docs/Verification.md)

## Data flow

The [generator](sql/02-seed.sql) uses seed 709 and release 1.1. All identities are synthetic. The simulation rotates rest days and includes partial absences, an assignment transfer, a quiet block, heavier Monday intake and deliberately slower replies in selected periods. No customer text or personal employment records are used.

```mermaid
erDiagram
    Agent ||--o{ Assignment : holds
    Queue ||--o{ Assignment : receives
    Assignment ||--o{ Shift : schedules
    Block ||--o{ Shift : specifies
    Shift ||--|| Attendance : records
    Queue ||--o{ Requirement : plans
    Block ||--o{ Requirement : specifies
    Queue ||--o{ Ticket : receives
```

The [SQL schema](sql/01-schema.sql) keeps schedule, attendance and requests separate. Assignment validity starts on ValidFrom and ends immediately before ValidTo. A blank end means open-ended. The February 16 exchange of two agents tests historical attribution. A shift belongs to its assigned queue on that date. The model excludes overtime, split shifts and individual performance rankings.

The generator inserts one snapshot in a transaction. Audit.Run records seed, version, cutoff and status. A failed generation rolls back the operations records and logs a batch error in staging.Reject. Release tests run separately. The build stops before exporting when a test fails. A published run flag alone does not prove that validation passed.

## Reporting grain

| Source or export | What one row represents | Key or purpose |
|---|---|---|
| [Shifts](data/Shifts.csv) | One agent working one scheduled block | ShiftID. Includes scheduled, worked, unplanned and other lost minutes |
| [Planner](data/planner) | One date and queue, with AM and PM columns | Unpivot to date × queue × block before comparing |
| [Coverage](data/Coverage.csv) | One date, queue and block | WorkDate, QueueID, BlockID. The requirement grid preserves unstaffed blocks |
| [Tickets](data/Tickets.csv) | One service request | TicketID. Opening date and period determine attribution |
| [Blocks](data/Blocks.csv) | One coverage row with aggregated request results | WorkDate, QueueName, Period. Includes blocks with zero requests |
| [Priority](data/Priority.csv) | One qualifying group at the end of a four-week window | WeekNo and PriorityRank. Gap is in minutes |

The Power BI model has six single-direction, one-to-many relationships. Calendar.WorkDate, Queues.QueueID and Periods.BlockID each filter Coverage and Tickets. There is no direct fact-to-fact relationship. The [SQL views](sql/03-report.sql) also aggregate staffing and tickets independently before joining. The day of the week uses a numeric prefix for Monday-first ordering.

## KPI contract

Intake is from 08:00 to 16:00 Toronto time. AM ends at noon. The cutoff is April 6, 2026 at 00:00 Toronto time (04:00 UTC). Late-day replies can come from an evening team outside staffing scope. Elapsed time is measured in UTC. Weeks begin on Monday, starting January 5.

| Metric | Rule |
|---|---|
| Requests | All tickets opened before cutoff in the selected intake cohort |
| Eligible | Deadline at or before cutoff, regardless of response status |
| On time | Eligible with a first human reply no later than exactly 120 minutes after opening |
| Misses | Eligible minus on time. Includes overdue unanswered tickets |
| Service rate | Total on time divided by total eligible |
| Coverage rate | Worked minutes divided by required minutes. Can exceed 100% |
| Absence rate | Unplanned lost minutes divided by scheduled minutes. Other lost time is excluded from the numerator |
| Uncovered hours | Sum of max(required − worked, 0) at the individual block level, divided by 60 |
| Flagged block | A positive shortage, at least 20 eligible requests and a service rate strictly below 90% |
| Priority | At least two flagged occurrences of a queue × weekday × period in four complete weeks. Rank all four weeks by shortage, then misses, queue name, weekday and period |

Rates use summed components and show blank on a zero denominator. No priority is reported before week four. The rolling flag measure looks back from the latest week in context, while the other Power BI columns reflect the selected period.

## Limits of the comparison

The planner files and coverage facts share a synthetic origin. Reconciliation tests transformations, not the accuracy of an outside staffing forecast. The two-hour reserve in the [trial query](sql/04-staffing-trial.sql) is a scenario input. Capacity changes do not alter the recorded reply timestamps.
