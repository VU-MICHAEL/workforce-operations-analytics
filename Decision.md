# Decision brief | Monday delivery coverage

**April 6, 2026 · Simulated operations review · Kitchener, Ontario**

Approve a one-shift pilot on April 13, 08:00–12:00 Toronto time. The planner should move a qualified Returns agent only if Delivery is short at least four hours and Returns has at least six hours above its requirement. Otherwise keep the roster unchanged. The two-hour reserve is a proposed precaution that the manager can adjust.

## Why Monday morning?

Delivery missed the 90% response target on all 13 Monday mornings. The first nine had 460 on-time replies out of 696 (66.1%). The last four had 199 out of 311 (64.0%). In nine of the ten rolling four-week reviews, this block ranked first by uncovered hours among recurring exceptions.

| Monday | Worked / required hours | Gap | On time / eligible | Returns spare | Move with 2 h reserve |
|---|---:|---:|---:|---:|---:|
| March 9 | 35 / 40 | 5 h | 52 / 79 | 8 h | 4 h |
| March 16 | 36 / 40 | 4 h | 48 / 76 | 4 h | 0 h |
| March 23 | 35 / 40 | 5 h | 49 / 79 | 6 h | 4 h |
| March 30 | 31 / 40 | 9 h | 50 / 77 | 7 h | 4 h |
| **Total** | **137 / 160** | **23 h** | **199 / 311** | **25 h** | **12 h** |

Delivery was scheduled for only 36 of the required 40 hours each morning. The planner should review the recurring allocation even if attendance improves. Friday afternoon order changes ranked second in the latest review with 15 hours uncovered and 19 missed replies. Thursday afternoon order changes had 61 misses despite only four hours uncovered. The supervisor should review handoffs and case complexity there.

## What the reserve changes

| Returns reserve | Feasible moves | Coverage added | Delivery gap remaining |
|---:|---:|---:|---:|
| 0 h | 4 | 16 h | 7 h |
| **2 h** | **3** | **12 h** | **11 h** |
| 4 h | 1 | 4 h | 19 h |

The zero-reserve option covers the most hours but leaves Returns exactly at plan on March 16. A four-hour reserve protects against losing a full agent but permits only one move. The two-hour option retains some flexibility while covering just over half the gap. No data on absence risk or service costs establishes an optimal reserve.

## Review on April 20

Before moving anyone, confirm training, the live backlog and individual availability. Aggregate spare time alone cannot establish that one person is free for the entire shift. Compare both queues with the four matched mornings. Delivery had 112 misses out of 311, and Returns had 15 out of 197. Record incoming volume, service rate, uncovered hours and backlog. Stop if Returns would fall below plan. One shift is insufficient to infer a causal effect.

These are synthetic records. Weekday demand and delays were built into the simulation. No transfer has taken place.

[Excel scenario](excel/Operations.xlsx) · [SQL comparison](sql/04-staffing-trial.sql) · [Underlying blocks](data/Blocks.csv) · [Ranking history](data/Priority.csv)
