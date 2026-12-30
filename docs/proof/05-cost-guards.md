# Proof 05 · Cost guards before any resource

## What
Limits and alerts exist before anything can cost money.

## Azure
| Guard | Setting |
| --- | --- |
| Budget `s2c-monthly-budget` | subscription or billing-account scope, monthly, 10 (your billing currency) |
| Alerts | actual 50 %, 80 %, 100 % → my email |
| Tags | come in Proof 03: every resource group gets project, owner and env (`infra/azure/main.tf`) |

![budget](img/05-budget.png)

## Snowflake
| Guard | Setting |
| --- | --- |
| Warehouse `PS2C_WH` | this project only; X-Small, auto-suspend after 60 s, auto-resume on |
| Resource monitor `PS2C_RM` | 10 credits a month on `PS2C_WH`; notify 75 %, suspend 90 %, suspend immediately 100 % |

SQL: [`snowflake/cost_guards.sql`](../../snowflake/cost_guards.sql)

![resource monitor](img/05-resource-monitor.png)

## Cost so far this month
| Where | Amount |
| --- | --- |
| Azure (Cost analysis, this month) | ___ (billing currency) |
| Snowflake (credits used on PS2C_WH this month) | ___ credits |
