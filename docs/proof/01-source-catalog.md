# Source catalog · every source, table and column

Built from the real files in Data-S2C `data/initial/` (and the code for the database and the stream). One section per table: where it is, its format, its key and how often it arrives, then every column with its normal name, type and one real example.

**6 sources · 14 tables.** `personal data` marks columns to mask later.

| # | Source | Tables |
|---|---|---|
| 1 | SAP | po_items · invoices · suppliers · fx_rates · cost_centers |
| 2 | Ariba Contracts | contracts · approvals |
| 3 | Warehouse (WMS) | goods_receipts |
| 4 | Ariba Sourcing | requests · events |
| 5 | Supplier risk | risk_esg · risk events (v1, v2, v3) |
| 6 | Reference | categories · savings_tracker |

### SAP · po_items (purchase order lines, EKPO)

**File:** data/initial/sap/po_items/*.csv · **Format:** CSV, `;` separated, decimal comma · **Key:** EBELN + EBELP · **Delivery:** daily file

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `EBELN` | PO number | text | 4500000045 | key part 1 |
| `EBELP` | PO line | text | 00010 | key part 2; leading zeros |
| `BUKRS` | company code | text | 2000 |  |
| `LIFNR` | supplier id | text | 0000100175 | joins suppliers; leading zeros |
| `BEDAT` | order date | date YYYYMMDD | 20260101 |  |
| `MATKL` | material group | text | LB-CON | maps to category |
| `TXZ01` | short text | text | Lab consumables |  |
| `MENGE` | quantity | decimal (comma) | 388,000 |  |
| `MEINS` | unit | text | BOX |  |
| `NETPR` | net price | decimal (comma) | 25,99 |  |
| `PEINH` | price unit | integer | 1 | NETWR = MENGE × NETPR ÷ PEINH |
| `NETWR` | net value | decimal (comma) | 10084,12 | spend amount |
| `WAERS` | currency | text | CHF | 6 values |
| `KOSTL` | cost center | text | 0000007100 | joins cost_centers |
| `KONNR` | contract number | text | (empty) | empty = no contract |
| `LOEKZ` | deletion flag | text | (empty) | L = deleted |
| `AEDAT` | changed on | date YYYYMMDD | 20260101 | newest version wins |

### SAP · invoices (invoice lines, RSEG)

**File:** data/initial/sap/invoices/*.parquet (examples from the 1 Nov 2026 delivery) · **Format:** Parquet (types stored) · **Key:** BELNR + GJAHR + BUZEI · **Delivery:** daily file

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `BELNR` | invoice number | text | 5230400001 | key part 1 |
| `GJAHR` | fiscal year | integer | 2026 | key part 2 |
| `BUZEI` | invoice line | integer | 1 | key part 3 |
| `BLDAT` | invoice date | date | 2026-10-31 |  |
| `BUDAT` | posting date | date | 2026-11-01 |  |
| `CPUDT` | entry date | date | 2026-11-01 |  |
| `LIFNR` | supplier id | text | 0000100091 | joins suppliers |
| `EBELN` | PO number | text | 4630400004 | joins po_items |
| `EBELP` | PO line | text | 00010 | joins po_items |
| `MENGE` | quantity | float | 35.0 |  |
| `WRBTR` | amount | float | 87919.10 |  |
| `WAERS` | currency | text | EUR |  |
| `SHKZG` | debit or credit | text | S | H = credit note, make negative |
| `XBLNR` | supplier's reference | text | INV-47722 |  |
| `STBLG` | reversed by | text | (empty) |  |

### SAP · suppliers (supplier master, CREMAS IDoc)

**File:** data/initial/sap/suppliers/*.xml · **Format:** XML (IDoc segments) · **Key:** LIFNR · **Delivery:** daily file (changes)

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `DOCNUM` | message number | text · segment EDI_DC40 | 0000000000000001 |  |
| `MESTYP` | message type | text · segment EDI_DC40 | CREMAS | CREMAS = supplier master |
| `CREDAT` | message date | text · segment EDI_DC40 | 20250503 |  |
| `LIFNR` | supplier id | text · segment E1LFA1M | 0000100001 | key |
| `NAME1` | name | text · segment E1LFA1M | Northstar Clinical Services BV |  |
| `LAND1` | country | text · segment E1LFA1M | NL |  |
| `ORT01` | city | text · segment E1LFA1M | Leiden | changes: SCD Type 2 |
| `STCEG` | VAT number | text · segment E1LFA1M | NL883543540 | bridge to Ariba and risk; 8 shared |
| `KTOKK` | account group | text · segment E1LFA1M | KRED |  |
| `SPERR` | blocked flag | text · segment E1LFA1M | (empty) | X = blocked |
| `ERDAT` | created on | text · segment E1LFA1M | 20240119 |  |
| `UPDAT` | updated on | text · segment E1LFA1M | 20250503 |  |
| `BANKS` | bank country | text · segment E1LFBKM | NL | personal data |
| `BANKL` | bank code | text · segment E1LFBKM | 60806024 | personal data |
| `IBAN` | bank account | text · segment E1LFBKM | NL789765045239749496 | personal data: mask |

### SAP · fx_rates (exchange rates, TCURR)

**File:** data/initial/sap/fx_rates/*.xml · **Format:** XML (`Cube` elements with attributes) · **Key:** month + currency · **Delivery:** daily file

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `Cube@time` | month | text YYYY-MM | 2025-01 | parent element |
| `Cube@currency` | currency | text | USD | 5 currencies, base EUR |
| `Cube@rate` | rate | decimal | 1.0789 | 1 EUR = rate × currency |
| `Cube@rateType` | rate type | text | M | M = monthly average |

### SAP · cost_centers (CSKS)

**File:** data/initial/sap/cost_centers/*.csv · **Format:** CSV, `,` separated · **Key:** kostl · **Delivery:** history only (real SAP: monthly)

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `kostl` | cost center | text | 0000001100 | key |
| `kokrs` | controlling area | text | SP01 |  |
| `bukrs` | company code | text | 1000 |  |
| `cost_center_name` | name | text | Plant Operations |  |
| `business_unit` | business unit | text | Pharmaceuticals |  |
| `responsible` | responsible person | text | Ben Garcia | personal data |
| `valid_from` | valid from | date | 2015-01-01 |  |
| `valid_to` | valid to | date | 9999-12-31 | 9999-12-31 = no end |
| `updated_at` | updated at | timestamp | 2025-01-05T06:00:00Z |  |

### Ariba Contracts · contracts

**File:** data/initial/ariba_contracts/contracts/*.json · **Format:** JSON, nested; list under `contracts` · **Key:** contractId · **Delivery:** daily file

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `contractId` | contract id | text | CW1000001 | key |
| `title` | title | text | Management consulting agreement… |  |
| `supplier.aribaId` | Ariba supplier id | text | S2000026 |  |
| `supplier.name` | supplier name | text | Harbor Packaging GmbH |  |
| `supplier.vatNumber` | supplier VAT | text | DE173574218 | joins SAP by VAT |
| `categoryId` | category | text | CAT-221 | joins categories |
| `eventId` | sourcing event | text | Doc6100001 | joins events |
| `value.amount` | contract value | number | 715540.69 |  |
| `value.currency` | currency | text | EUR |  |
| `term.startDate` | start date | text | 2026-10-24 |  |
| `term.endDate` | end date | text | 2028-10-22 |  |
| `term.signedDate` | signed date | text | 2026-10-12 |  |
| `term.noticePeriodDays` | notice period (days) | number | 30 |  |
| `term.autoRenew` | auto renew | text | N | written 4 ways: N, true, True, Y |
| `status` | status | text | Active | Active, Expired, Draft |
| `owner.name` | owner name | text | Jonas Schmidt | personal data |
| `owner.email` | owner email | text | jonas.schmidt@samplepharma.example | personal data |
| `isDeleted` | deleted flag | boolean | False |  |
| `lastStatusChangeAt` | last status change | text | 2026-10-24T09:00:00Z |  |
| `lineItems` | contract lines | list | list of 1 | nested list: lineNo, materialGroup, description, unitPrice, uom |
| `amendments` | amendments | list | list of 0 | nested list: amendmentId, effectiveDate, valueChange, reason |

### Ariba Contracts · approvals

**File:** data/initial/ariba_contracts/approvals/*.csv · **Format:** CSV · **Key:** approval_id · **Delivery:** history only

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `approval_id` | approval id | text | APR-00001 | key |
| `contract_id` | contract id | text | CW1000001 | joins contracts |
| `step` | approval step | integer | 1 | 1–3 per contract |
| `approver_id` | approver id | text | E022 |  |
| `approver_name` | approver name | text | Anna Patel | personal data |
| `approver_email` | approver email | text | anna.patel@samplepharma.example | personal data |
| `approver_manager_id` | approver's manager | text | E006 |  |
| `approver_title` | job title | text | Buyer |  |
| `decision` | decision | text | Approved |  |
| `decided_at` | decided at | timestamp | 2026-10-04T10:00:00Z |  |

### Warehouse (WMS) · goods_receipts

**Where:** Azure SQL table `dbo.goods_receipts` · **Format:** SQL table · **Key:** mblnr + mjahr + zeile · **Delivery:** MERGE after each SAP delivery

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `mblnr` | material document | varchar(10) | — | key part 1 |
| `mjahr` | document year | smallint | — | key part 2 |
| `zeile` | document line | smallint | — | key part 3 |
| `ebeln` | PO number | varchar(10) | — | joins po_items |
| `ebelp` | PO line | varchar(5) | — | joins po_items |
| `lifnr` | supplier id | varchar(10) | — |  |
| `bukrs` | company code | varchar(4) | — |  |
| `bwart` | movement type | varchar(3) | — | 101 = goods receipt |
| `budat` | posting date | date | — |  |
| `menge` | quantity received | decimal(15,3) | — |  |
| `meins` | unit | varchar(3) | — |  |
| `source_file` | source file | varchar(200) | — | which PO file it came from |
| `updated_at` | updated at | datetime2(3) | — | watermark for incremental reads |

### Ariba Sourcing · requests

**File:** data/initial/ariba_sourcing/requests/*_page_00N.json (3 pages) · **Format:** JSON envelope: `result` + `meta` · **Key:** request_id · **Delivery:** API, +5 rows a day

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `request_id` | request id | text | REQ1001001 | key |
| `short_description` | what is asked for | text | Lab consumables for R&D |  |
| `category_id` | category | text | CAT-131 | joins categories |
| `business_unit` | business unit | text | R&D |  |
| `estimated_value` | estimated value | text | 787000 | number stored as text |
| `currency` | currency | text | EUR |  |
| `requested_by.name` | requester name | text | Liam Miller | personal data |
| `requested_by.email` | requester email | text | liam.miller@samplepharma.example | personal data |
| `status` | status | text | Awarded |  |
| `created_at` | created at | text | 2025-12-08 13:00:00 |  |
| `updated_at` | updated at | text | 2025-12-29 15:00:00 | used by updated_since |
| `sla_due_date` | due date | text | 2026-01-22 |  |
| `linked_event_id` | sourcing event | text | Doc6100102 | "" and null both mean none |

### Ariba Sourcing · events

**File:** data/initial/ariba_sourcing/events/*.json · **Format:** JSON, nested; list under `records` · **Key:** eventId · **Delivery:** history only

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `eventId` | event id | text | Doc6100001 | key |
| `title` | title | text | Management consulting - R&D 2026 |  |
| `eventType` | event type | text | Auction | RFQ, Auction, RFI, RFP |
| `status` | status | text | Completed |  |
| `request.requestId` | request id | text | REQ1001219 | joins requests |
| `category.id` | category id | text | CAT-221 |  |
| `category.name` | category name | text | Management consulting |  |
| `owner.name` | owner name | text | Mila Kowalski | personal data |
| `owner.email` | owner email | text | mila.kowalski@samplepharma.example | personal data |
| `createdDate` | created | text | 2026-09-05T09:00:00Z |  |
| `openDate` | opened | text | 2026-09-07T09:00:00Z |  |
| `closeDate` | closed | text | 2026-09-28T09:00:00Z |  |
| `awardDate` | awarded | text | 2026-10-03T09:00:00Z |  |
| `baselineSpend.amount` | spend before | number | 999996.51 |  |
| `baselineSpend.currency` | currency | text | EUR |  |
| `bids` | bids | list | list of 10 | nested list: bidId, round, supplier{aribaId,name,vatNumber}, bidAmount, currency, submittedAt |
| `award.aribaSupplierId` | winning supplier | text | S2000026 |  |
| `award.awardedAmount` | awarded amount | number | 715540.69 | equals the contract value |
| `updatedAt` | updated at | text | 2026-10-03T12:00:00Z |  |

### Supplier risk · risk_esg (weekly report)

**File:** data/initial/supplier_risk/risk_esg/*.json · **Format:** JSON; list under `suppliers` · **Key:** supplier.vatNumber · **Delivery:** history only (real: weekly)

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `supplier.name` | supplier name | text | Cobalt Chemicals GmbH |  |
| `supplier.vatNumber` | supplier VAT | text | DE909134796 | key; joins SAP by VAT |
| `supplier.dunsNumber` | DUNS number | text | 329509408 |  |
| `supplier.country` | country | text | DE |  |
| `scores.financialRisk` | financial risk score | number | 5 | 1–10 |
| `scores.paydex` | payment score | number | 57 |  |
| `scores.failureScore` | failure score | number | 27 |  |
| `esg.ecovadisScore` | ESG score | number | 76 |  |
| `esg.medal` | ESG medal | text | Silver | can be missing |
| `assessedAt` | assessed on | text | 2026-03-21 |  |
| `nextReviewDue` | next review due | text | 2027-03-21 |  |

### Supplier risk · risk events (live stream, 3 versions)

**Where:** Event Hub `risk-events` · **Format:** JSON messages · **Key:** v3 eventId; v1/v2 have none (VAT + time) · **Delivery:** every hour, 2 resends per batch

| Version | Field | Normal name | Type | Example | Note |
|---|---|---|---|---|---|
| v1 | `schemaVersion` | schema version | integer | 1 |  |
| v1 | `supplierVat` | supplier VAT | text | DE173574218 |  |
| v1 | `riskScore` | risk score | integer | 42 |  |
| v1 | `eventType` | event type | text | NEWS |  |
| v1 | `occurredAt` | time | ISO text | 2026-11-02T10:15:00Z |  |
| v2 | `schema_version` | schema version | integer | 2 | new name |
| v2 | `supplier.vat` | supplier VAT | text | DE173574218 | now nested |
| v2 | `score` | risk score | integer | 42 | new name |
| v2 | `category` | event type | text | NEWS | new name |
| v2 | `ts` | time | epoch milliseconds | 1793614500000 | new format |
| v3 | `version` | schema version | text | "3" | now text |
| v3 | `eventId` | event id | uuid text | (random) | only v3 has an id |
| v3 | `supplier.vatNumber` | supplier VAT | text | DE173574218 |  |
| v3 | `supplier.name` | supplier name | text | Harbor Packaging GmbH |  |
| v3 | `risk.score` | risk score | integer | 42 |  |
| v3 | `risk.level` | risk level | text | MEDIUM | HIGH / MEDIUM / LOW |
| v3 | `eventType` | event type | text | NEWS |  |
| v3 | `eventTime` | time | ISO text | 2026-11-02T10:15:00Z |  |
| v3 | `source` | source | text | RiskCo Intelligence (fictional) |  |

_Examples for risk events are illustrative values in the generator's format; events are not saved as files._

### Reference · categories

**File:** data/initial/reference/categories/*.csv · **Format:** CSV · **Key:** category_id · **Delivery:** when a person changes it

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `category_id` | category id | text | CAT-100 | key |
| `category_name` | name | text | Direct materials |  |
| `parent_category_id` | parent category | text | (empty) | empty on level 1 |
| `level` | level | integer | 1 | 1 or 2 |
| `unspsc_code` | UNSPSC code | text | (empty) |  |
| `sap_material_group` | SAP material group | text | (empty) | joins po_items.MATKL |
| `is_active` | active flag | text | Y | 2 inactive |
| `valid_from` | valid from | date | 2015-01-01 |  |
| `valid_to` | valid to | date | 9999-12-31 |  |
| `updated_at` | updated at | timestamp | 2026-01-02T08:00:00Z |  |

### Reference · savings_tracker

**File:** data/initial/reference/savings_tracker/*.xlsx · **Format:** Excel; 2 title rows above the header, an empty row and a TOTAL row · **Key:** Savings ID · **Delivery:** when a person changes it

| Column | Normal name | Type | Example | Note |
|---|---|---|---|---|
| `Savings ID` | savings id | text | SAV-0001 | key, but 3 duplicates |
| `Event ID` | sourcing event | text | Doc6100001 | joins events |
| `Category` | category name | text | Management consulting | 3 rows "Unmapped" |
| `Supplier` | supplier name | text | Harbor Packaging GmbH |  |
| `Baseline (EUR)` | spend before | number | 999996.51 |  |
| `Negotiated (EUR)` | agreed price | number | 715540.69 |  |
| `Savings (EUR)` | savings | number | 284455.82 |  |
| `Savings Date` | savings date | date or text | 03/10/2026 | 21 dates stored as text |
| `Validated by Finance` | validated | text | yes | "Yes" written 4 ways |
| `Owner` | owner | text | Mila Kowalski | personal data |
| `Comments` | comments | text | Verified with finance |  |
