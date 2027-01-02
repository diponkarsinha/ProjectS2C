# Proof 08 · All 5 sources land in one landing zone

## What
One day of data from all 5 source systems, in one place, one folder per table and day: landing/<system>/<table>/yyyy/mm/dd/.

## How each source arrives
| Source | How it arrives | Landing path | Format |
| --- | --- | --- | --- |
| SAP ERP | pushed (Data-S2C daily_delivery) | sap/<table>/yyyy/mm/dd/ | CSV, Parquet, XML |
| Ariba Contracts | pushed | ariba_contracts/<table>/yyyy/mm/dd/ | JSON, CSV |
| Reference lists | pushed | reference/<table>/yyyy/mm/dd/ | CSV, Excel |
| WMS database | pulled by ADF (pl_copy_sql) | wms/goods_receipts/yyyy/mm/dd/ | Parquet |
| Ariba Sourcing API | pulled by ADF (pl_pull_ariba_api) | ariba_sourcing/requests/yyyy/mm/dd/ | JSON |
| Supplier risk stream | Event Hubs Capture | supplier_risk/risk_events/yyyy/mm/dd/ | Avro |

`landing/_deliveries/yyyy/mm/dd/_SUCCESS` is written last by the file delivery: its manifest lists every file and size, so the load can check the day is complete.

## Proof
- The landing tree for one date: ![landing](img/08-landing-tree.png)
- The _SUCCESS manifest: ![success](img/08-success.png)
- Event Hubs switched off again (cost): ![off](img/08-eventhub-off.png)
- Turned on in PR #34, off in PR #35
