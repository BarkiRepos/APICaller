# Spendcube PO Invoice Extraction

For step-by-step operating instructions, see [How to use Spendcube invoice extraction](Spendcube-User-Guide.md).

## Scope and outputs

Built from `Purchase order invoice data template.xlsx`, sheet `Invoice Data`, rows 3?51. All 49 requested fields are retained in their original order. The workbook is a field specification, not an instruction to send data anywhere.

As requested, the default scope is **all posted purchase invoices**, not only PO-linked invoices. Each non-comment posted purchase invoice line becomes one record, including G/L, item, resource, fixed-asset, and item-charge lines. Credit memos, unposted documents, and vendor-journal invoices without Purch. Inv. Header/Line records are outside scope. Cancelled/prepayment invoices remain included and carry warnings; this is an invoice extraction, not net spend after credits/prepayments.

Outputs:

- **Excel:** `Invoice Data` contains the 49 requested columns; `Extraction Warnings` contains BC document/line identity, invoice currency/amount, refresh time, and field-gap warnings. The source workbook is unchanged. Original document formatting is not reproduced.
- **Read-only API:** persisted company-scoped rows with typed fields, stable SystemId, refresh time, invoice currency/amount, USD-availability flag, and warnings.
- **Review list:** all staged columns and warnings in Business Central.

## Setup and use

1. Publish the extension and assign **SPENDCUBE EXTRACT** to the extraction user. Purchase data access is read-only; writes are limited to extension setup/staging. API callers must also have BC API access and company access.
2. Search for **Spendcube PO Invoice Extraction**, or open it from the API configuration list.
3. Enter the global **Company Code** and inclusive posting-date **Start Date / End Date**. The initial UI window is the previous month through the BC work date; change Start Date to the required historical coverage.
4. Leave **PO Invoices Only** disabled for the chosen all-invoice scope.
5. Configure Segment, Profit Center, Category, Subcategory, Commodity, Contract, Cost Account, Cost Account Type, and WBS dimensions where relevant. No dimension code is guessed. Values are read from the posted line Dimension Set ID.
6. **Convert to USD** defaults to enabled. Set up USD currency and posting-date exchange rates if LCY is not USD. LCY amounts use the posted invoice currency factor; USD uses posting-date BC rates. Missing USD conversion is flagged instead of exporting a fabricated amount. API consumers must honor `usdAmountAvailable`; when false, numeric `amount` is not a usable USD value.
7. Enable **Shipment Method as Incoterms** only if the company uses shipment-method codes as the requested Incoterms codes.
8. Choose **Refresh invoice data**, review warnings, then **Export template to Excel**. Export reads staged data; it does not silently refresh. Refresh again after changing mappings/settings or posting/payment data.

## Scheduled automation

Create a recurring Job Queue Entry with **Object Type to Run = Codeunit** and **Object ID to Run = 50105** (`Spendcube Extraction`), using a user with the extraction permission set. Set the schedule in BC after validating a manual run.

The job uses the company-specific `DEFAULT` setup. **Job Queue Through Today** defaults to enabled: each run advances End Date to the current calendar date and refreshes all invoices from the configured Start Date. Disable it for a fixed date window. A fixed Start Date means older invoices are refreshed too, including their changing payment status; choose the history window with performance in mind.

A refresh is one transaction with no internal commits. It serializes refreshes through the setup/staging tables, upserts by BC posted document number and invoice line number, and preserves API IDs. Stale rows are removed only within the refreshed date window. Rows from previously refreshed windows outside that range remain stored; filter API/review consumption by the intended date range. Failures retain the prior snapshot. API delivery/network scheduling is not configured automatically.

## API integration

Entity route relative to the deployment's BC API base:

```text
/api/barki/spendcube/v1.0/companies({companyId})/poInvoiceLines
```

Use authenticated GET requests. POST/PATCH/DELETE are disabled. Fetch all pages using the returned `@odata.nextLink`; do not assume the first response contains every invoice. Filter by `invoicePostingDate` for the desired extraction period. Refreshes do not invoke outbound HTTP or send invoice data to Azure.

Use company ID plus `postedDocumentNo` plus `invoiceLineNumber` as the business key, or company ID plus `id` as the API key. Supplier `invoiceNumber` can repeat across vendors and is not the staging key. `lastModifiedAt` changes when rows refresh, even if their business values are unchanged. Deleted staging rows have no tombstones; a full replacement pull of each requested window is the supported synchronization model, rather than an incremental-only feed.

Exact API property names and metadata are in [spendcube-fields.json](spendcube-fields.json).

## Field mapping

Join spine: `Purch. Inv. Header.No.` = `Purch. Inv. Line.Document No.`. Linked receipts use invoice line `Receipt No.` + `Receipt Line No.`. Vendor names/dates/description are read from posted records when available. Current master names and current vendor terms are explicitly identified below. Amounts exclude VAT after discounts except Unit Price/Net Price, which retain the invoice pricing basis and the template's multiplication definition.

| # | Template field | Important | BC source / calculation | Mapping notes |
| --- | --- | --- | --- | --- |
| 1 | Vendor ID | Yes | `Purch. Inv. Header`: `Buy-from Vendor No.` | Posted buying vendor; pay-to vendor may differ. |
| 2 | Vendor Name | Yes | `Purch. Inv. Header`: `Buy-from Vendor Name` | Historical name from the posted document. |
| 3 | Invoice Posting Date | Yes | `Purch. Inv. Header`: `Posting Date` | Date-window filter, inclusive. |
| 4 | Invoice Number | Yes | `Purch. Inv. Header`: `Vendor Invoice No.` | External supplier invoice number; blank is warned. BC identifier is supplied separately. |
| 5 | Invoice Line Number | Yes | `Purch. Inv. Line`: `Line No.` | One row per non-comment posted line; stable key also includes BC posted document number. |
| 6 | Invoice Line Description | Yes | `Purch. Inv. Line`: `Description + Description 2` | Historical invoice description. |
| 7 | PO Number | Yes | `Purch. Inv. Line / Purch. Rcpt. Line`: `Order No.` | Line order reference, with linked receipt fallback; never guessed from invoice header for mixed-order invoices. |
| 8 | PO Line Number | Yes | `Purch. Inv. Line / Purch. Rcpt. Line`: `Order Line No.` | Line reference, with linked receipt fallback. |
| 9 | PO Line Description | Yes | `Purch. Rcpt. Line`: `Description + Description 2` | Linked receipt snapshot of PO description. Blank without a receipt; no live-order guess. |
| 10 | Material ID | Yes | `Purch. Inv. Line`: `No.` | Only for Item lines; non-item lines remain blank. |
| 11 | Material Description | Yes | `Purch. Inv. Line`: `Description + Description 2` | Posted description for Item lines. |
| 12 | Material Type | No | `Purch. Inv. Line`: `Type` | BC purchase-line type, not a global material classification. |
| 13 | Material Category | No | `Purch. Inv. Line`: `Item Category Code` | Posted item category for Item lines. |
| 14 | Material Group | Yes | `Purch. Inv. Line`: `Item Category Code` | Same code as Material Category; global group hierarchy needs business validation. |
| 15 | Material Group Name | Yes | `Item Category`: `Description` | Current master name, joined on posted Item Category Code; may differ from historical master. |
| 16 | Quantity | Yes | `Purch. Inv. Line`: `Quantity` | Invoice unit quantity, not base-unit quantity. |
| 17 | UOM Invoice | Yes | `Purch. Inv. Line`: `Unit of Measure Code` | Invoice UOM code. |
| 18 | Unit Price  | Yes | `Purch. Inv. Line`: `Direct Unit Cost` | Billed price in invoice currency, following the invoice VAT-inclusive/exclusive pricing basis. |
| 19 | Net Price | Yes | `Purch. Inv. Line`: `Quantity * Direct Unit Cost` | Template definition before line/invoice discounts. May include VAT when invoice prices include VAT; warning supplied. |
| 20 | UOM PO | Yes | `Purch. Rcpt. Line`: `Unit of Measure Code` | Linked receipt snapshot of PO UOM. |
| 21 | Local Currency | Yes | `General Ledger Setup`: `LCY Code` | BC company local currency; invoice currency supplied separately. |
| 22 | Local Amount | Yes | `Purch. Inv. Line / Purch. Inv. Header`: `Amount / Currency Factor` | VAT-exclusive, after discounts. Blank Currency Code means LCY and no division. Rounded to LCY amount precision. |
| 23 | Amount | Yes | `Currency Exchange Rate / Currency`: `USD conversion of Local Amount` | Posting-date BC rate with USD rounding precision; USD LCY needs no rate. Missing rate/configuration: blank Excel amount, API usdAmountAvailable=false. |
| 24 | Category | No | `Dimension Set Entry`: `Configured Category Dimension` | Posted line dimension value code. |
| 25 | Sub-Category | No | `Dimension Set Entry`: `Configured Subcategory Dimension` | Posted line dimension value code. |
| 26 | Commodity | No | `Dimension Set Entry`: `Configured Commodity Dimension` | Posted line dimension value code. |
| 27 | Document Date | Yes | `Purch. Inv. Header`: `Document Date` | Historical invoice document date. |
| 28 | Payment Method | Yes | `Purch. Inv. Header`: `Payment Method Code` | Code, not a global payment-method label. |
| 29 | PO Payment terms | Yes | `Purch. Rcpt. Header`: `Payment Terms Code` | Receipt snapshot of PO terms, not invoice terms or current order terms. |
| 30 | Vendor Payment terms | Yes | `Vendor`: `Payment Terms Code` | Current buy-from vendor master terms, not a historical contract record. |
| 31 | Payment Date | Yes | `Vendor Ledger Entry`: `Closing payment Posting Date` | Only closed invoices whose closing ledger entry is a non-reversed Payment for the same vendor. Last closing payment date, not a complete payment history. |
| 32 | Posting Date | Yes | `Purch. Inv. Header`: `Posting Date` | Same as Invoice Posting Date. |
| 33 | Segment | Yes | `Dimension Set Entry`: `Configured Segment Dimension` | Posted line dimension code. |
| 34 | Company Code | Yes | `Spendcube Setup`: `Company Code` | Required global identifier supplied by the business. |
| 35 | Company Name | Yes | `Company Information`: `Name` | Current company master name. |
| 36 | Country | Yes | `Company Information`: `Country/Region Code` | Buying company country, not supplier country. |
| 37 | Plant | Yes | `Purch. Inv. Line`: `Location Code` | BC location treated as plant; confirm global organization mapping. |
| 38 | Plant Name | Yes | `Location`: `Name` | Current master, joined by posted Location Code. |
| 39 | Incoterms | Yes | `Purch. Inv. Header`: `Shipment Method Code, opt-in` | Blank unless Shipment Method as Incoterms is enabled after verifying equivalence. |
| 40 | Contract ID | Yes | `Dimension Set Entry`: `Configured Contract Dimension` | Blank without a configured posted-line dimension; no contract reference inferred. |
| 41 | Cost Account Number | Yes | `Dimension Set Entry`: `Configured Cost Account Dimension` | Business-defined cost-account/cost-center code; validate the global meaning. |
| 42 | Cost Account Name | Yes | `Dimension Value`: `Name for Cost Account Dimension` | Current dimension master description. |
| 43 | Profit Center Code | Yes | `Dimension Set Entry`: `Configured Profit Center Dimension` | Posted line dimension code. |
| 44 | Profit Center Name | Yes | `Dimension Value`: `Name for Profit Center Dimension` | Current dimension master description. |
| 45 | G/L Account | Yes | `Purch. Inv. Line`: `No. for G/L Account lines` | Exact only for G/L Account lines. No item/fixed-asset/resource posting-account inference; blank and warned otherwise. |
| 46 | GL Account Description | Yes | `G/L Account`: `Name` | Current master joined by exact G/L line account. |
| 47 | Cost Account Type | Yes | `Dimension Set Entry`: `Configured Cost Account Type Dimension` | No arbitrary global classification inferred from BC account type. |
| 48 | WBS Element | Yes | `Dimension Set Entry / Purch. Inv. Line`: `Configured WBS Dimension or Job No./Job Task No.` | Configured dimension takes priority; project/task fallback only when no WBS dimension is configured. |
| 49 | WBS Description | Yes | `Dimension Value / Job Task`: `Dimension name or task Description` | Current dimension or project task master description. |

## Validation and acceptance

The production extension compiles with the installed AL compiler and local BC 28.x symbols. The compiled review package is [APICaller_Spendcube_1.0.0.0.app](../build/APICaller_Spendcube_1.0.0.0.app). Its manifest still targets BC 27; compilation with BC 27 symbols and live sandbox checks are required before deploying to BC 27. No live BC data, exchange rates, Job Queue run, or API/Excel download was available in this workspace.

Run the workbook contract check:

```powershell
python tests/test_spendcube_contract.py "C:/Users/t1debabr_ivmk/Documents/Purchase order invoice data template.xlsx"
```

Before global delivery, validate these cases in a BC sandbox:

| Case | Expected result |
| --- | --- |
| LCY invoice, quantity 2, direct unit cost 50, line Amount 90 after discount | Unit Price 50, Net Price 100, Local Amount 90; VAT excluded from Local Amount |
| Foreign invoice line Amount 100, posted Currency Factor 2 | Local Amount 50, rounded to LCY precision; USD then uses posting-date BC rate |
| Missing USD rate | Blank Amount cell in Excel; `usdAmountAvailable=false` and warning in API |
| Receipt-linked invoice from deleted/multiple POs | Line-specific order number/line, receipt description/UOM/terms; no header-only order guess |
| Invoice with no PO | Included by default with blank PO fields/warning; excluded when PO-only is enabled |
| Comment line | Excluded; no extra zero-spend record |
| Repeated refresh of the same window | Same row count and API IDs, no duplicate invoice lines |
| Changed mapping or PO-only setting | Rebuilt rows in selected window; stale excluded rows removed |
| Unpaid/partial/credit-settled invoice | Payment Date blank; warning provided |
| Invoice closed by a non-reversed payment | Payment Date is closing payment posting date |
| Dimension absent on posted line | Blank classification field; important missing fields warned |
| G/L line versus item/FA/resource line | Exact G/L account only for G/L line; no guessed item account |
| Date boundaries and multiple companies | Inclusive date range; independent company staging/setup |
| Forced refresh failure | Previous snapshot retained; no partial replacement |
| API caller attempts writes | POST/PATCH/DELETE rejected |
| Text starting with = or containing punctuation | Excel text cell, not a formula; original text retained |

Confirm the global definitions of Material Group, Country, Plant, Cost Account, Net Price, Local Currency/Amount, and Payment Date against these mappings. Missing mandatory data is visible, but this first tool cannot manufacture ERP fields that are absent or unmapped. The exact posted G/L allocation for non-G/L purchase lines, complete payment application history, and global taxonomy transformations would require additional agreed mappings and joins.
