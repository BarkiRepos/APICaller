# How to use Spendcube invoice extraction

This guide explains how to extract Business Central purchase invoice data for the global Spendcube process. The tool produces the 49 fields requested in your purchase order invoice data template.

## 1. Before you start

Ask your Business Central administrator to install the updated APICaller extension and assign the **SPENDCUBE EXTRACT** permission set to your user in the company you will extract.

You will need:

- Your company's global Spendcube company code.
- The invoice posting-date period you want to extract.
- Your company's dimension mappings, if classification and organizational fields are required.
- USD exchange rates in Business Central if the company local currency is not USD.

The extension has been compiled using local BC 28.x symbols. Its manifest targets BC 27; your administrator should validate it against the target environment before production use. Live extraction and downloads have not yet been tested in this workspace.

## 2. Open the tool

1. Select the Business Central company whose invoices you want.
2. Open **Tell Me** using the search icon or **Alt+Q**.
3. Search for **Spendcube PO Invoice Extraction** and open the page.

You can also open it through the **Spendcube PO Invoice Extraction** action on the API configuration list. Each Business Central company has its own setup and extracted data.

## 3. Configure your extraction

| Setting | What to enter |
| --- | --- |
| Company Code | The company identifier agreed with the global Spendcube team. This is required. |
| Start Date | First invoice posting date to include. |
| End Date | Last invoice posting date to include. Both date boundaries are included. |
| PO Invoices Only | Leave disabled to include all posted purchase invoices, as requested. Enable to include only invoice lines with a purchase order reference. |
| Convert to USD | Enable to populate the template's USD Amount. If local currency is not USD, configure USD currency and posting-date exchange rates in BC. |
| Shipment Method as Incoterms | Enable only if your company uses shipment-method codes as the required Incoterms codes. Otherwise leave disabled. |
| Job Queue Through Today | Controls scheduled refreshes. When enabled, scheduled runs advance End Date to the current calendar date. Manual refreshes use the dates displayed on the page. |

For example, to extract September 2026, enter **1 September 2026** as Start Date and **30 September 2026** as End Date. Enter your actual global company code; do not substitute an example identifier.

On first opening, the tool suggests a start date one month before the BC work date and an end date equal to the work date. This is a rolling one-month suggestion, not automatically the previous calendar month. Change both dates to your reporting period.

### Map your dimensions

Use the lookup on each dimension field to select the corresponding BC dimension. These are company-specific mappings; the tool does not guess them.

| Setup field | Spendcube output |
| --- | --- |
| Segment Dimension | Segment |
| Profit Center Dimension | Profit Center Code and Name |
| Category Dimension | Category |
| Subcategory Dimension | Sub-Category |
| Commodity Dimension | Commodity |
| Contract Dimension | Contract ID |
| Cost Account Dimension | Cost Account Number and Name |
| Cost Account Type Dimension | Cost Account Type |
| WBS Dimension | WBS Element and Description |

The values must exist on the posted invoice line's dimension set to be extracted. Configuring a dimension does not fill missing values on older invoices. If WBS Dimension is blank, the tool can use the invoice line's project number and project task instead.

If you do not yet know a mapping, leave it blank and review the warnings with your finance or Spendcube team.

## 4. Extract the invoices

1. Check the company, dates, and settings.
2. Choose **Refresh invoice data**.
3. Wait for the message showing how many invoice lines were extracted.
4. Check **Last Refresh At** and **Last Row Count** on the setup page.

The count represents invoice lines, not invoice documents. Repeating a refresh updates existing rows without duplicating the same posted document and line.

Run another refresh whenever you change mappings, currency settings, or scope, or when you need newly posted invoices or updated payment status. Refresh updates the selected period; previously extracted rows outside that period remain stored.

## 5. Review the data

Choose **Review extracted rows**. Filter **Invoice Posting Date** to your reporting period because the review list can also contain rows from earlier extraction windows.

Check several representative invoices against their posted documents, including an item invoice, a G/L invoice, a foreign-currency invoice, and an invoice linked to a purchase order. Check **Data Warnings** and **USD Amount Available** before using the data.

| Warning or missing value | Meaning and next step |
| --- | --- |
| No purchase order link | The line has no recorded PO reference. This is expected for some invoices when extracting all invoices. |
| PO detail/terms unavailable | There is no linked posted receipt from which to retrieve the PO description, UOM, and terms. |
| USD conversion unavailable | Check USD currency and the exchange rate effective on the invoice posting date, then refresh. |
| USD conversion disabled | Enable conversion if USD Amount is required, then refresh. |
| Dimension mappings not configured | Complete the agreed mappings and refresh. |
| Important template fields unavailable/not applicable | Review the named fields. Some may legitimately be absent for that line type; others require source data or mappings. |
| G/L account unavailable for non-G/L lines | The tool exports an exact G/L account only for G/L Account invoice lines. It does not infer accounts for item, resource, or fixed-asset lines. |
| Payment Date unavailable | The invoice is unpaid, partially paid, or has no verified closing payment. A credit-memo settlement is not exported as a payment. |
| Cancelled or prepayment invoice | Review its treatment with the Spendcube team to avoid overstating spend. Purchase credit memos are outside this extract. |

Warnings do not automatically block export. Review missing important fields with the Spendcube team before delivering the file.

## 6. Export to Excel

1. Return to **Spendcube PO Invoice Extraction**.
2. Confirm the required date range and run a refresh if the data or settings changed.
3. Choose **Export template to Excel**.
4. Save the downloaded workbook when prompted.

The workbook contains:

| Worksheet | Contents |
| --- | --- |
| Invoice Data | All 49 template columns in the requested order. |
| Extraction Warnings | BC posted document number, invoice line number, invoice currency, invoice amount excluding VAT, extraction time, and warnings. |

Export uses already extracted data within the selected dates and the PO-only setting. It does not refresh automatically. If no rows match, refresh the required period first.

The original template file is unchanged. The export preserves its requested columns but does not reproduce the original workbook's formatting. The tool downloads the file to you; it does not automatically upload it to the global Spendcube platform.

### Understand the amounts

- **Unit Price:** billed direct unit cost in invoice currency, using the invoice's VAT-inclusive or VAT-exclusive pricing basis.
- **Net Price:** Quantity multiplied by Unit Price, before discounts, following the supplied template definition.
- **Local Currency:** the BC company's local currency.
- **Local Amount:** posted line amount excluding VAT and after discounts, converted using the posted invoice currency factor.
- **Amount:** Local Amount converted to USD using the BC exchange rate on the invoice posting date. It is blank in Excel when conversion is unavailable.

Unit Price/Net Price and Local Amount can differ because of discounts, currency conversion, or VAT-inclusive pricing. The warnings worksheet also provides the posted invoice-currency amount excluding VAT for comparison.

## 7. Schedule automatic refreshes

Complete and validate a manual extraction first. Then ask your administrator to create a recurring entry in **Job Queue Entries** for the same BC company.

| Job Queue setting | Value |
| --- | --- |
| Object Type to Run | Codeunit |
| Object ID to Run | 50105 |
| Object name | Spendcube Extraction |
| Recurrence | The frequency agreed for the Spendcube process |
| Running user | A user with SPENDCUBE EXTRACT and access to the company |

The scheduled run uses the company's saved setup. With **Job Queue Through Today** enabled, it refreshes from the configured Start Date through the current calendar date. Keep Start Date at the beginning of the history you need refreshed, including older invoices whose payment status may change.

Monitor the Job Queue log and the setup's **Last Refresh At** and **Last Row Count**. If a refresh fails, the previous extracted snapshot remains available; its timestamp helps identify that it is older data.

Scheduling refreshes updates the extracted records. It does not schedule Excel downloads or send files to Spendcube. For unattended retrieval, use the API integration below.

## 8. Connect an automated data consumer

Provide your integration team with this read-only endpoint, relative to your deployment's BC API base:

```text
/api/barki/spendcube/v1.0/companies({companyId})/poInvoiceLines
```

The team must configure the environment URL, authentication, company ID, and API access. The endpoint reads the extracted snapshot; it does not run a refresh.

For reliable delivery:

- Filter `invoicePostingDate` to the required reporting period.
- Follow every returned `@odata.nextLink` to retrieve all pages.
- Use company ID plus `postedDocumentNo` plus `invoiceLineNumber` as the business key.
- Check `dataWarnings`, `extractedAt`, and `usdAmountAvailable`. When USD availability is false, do not treat the numeric `amount` as a valid USD value.
- Replace the downstream data for the complete requested date window on each pull. Staging deletions do not provide deletion notifications for incremental synchronization.

The API does not allow creating, modifying, or deleting rows. See [the technical mapping and integration guide](Spendcube.md) and [the API field definitions](spendcube-fields.json) for the full contract.

## 9. Troubleshooting

| Problem | What to check |
| --- | --- |
| Cannot find/open the page | Confirm the extension is installed, the correct company is selected, and your user has SPENDCUBE EXTRACT. |
| Company Code error | Enter the global Spendcube identifier on the setup page. |
| Date error | Enter both dates and ensure End Date is on or after Start Date. |
| LCY Code error | Ask finance/admin to configure the company local currency in General Ledger Setup. |
| Currency Factor error | Ask finance/admin to inspect the posted foreign-currency invoice. Refresh stops rather than guessing its local amount. |
| Zero lines or no Excel rows | Check the posting dates, company, presence of posted purchase invoices, and PO-only setting. Then refresh. |
| Missing recent invoices | Extend End Date and refresh, or check the scheduled Job Queue run and Through Today setting. |
| Data still shows old mappings | Refresh after changing setup; export alone does not recalculate rows. |
| Missing invoice number | This output uses the supplier's Vendor Invoice No. Use Posted Document No. in the review/warnings data to locate the BC invoice. |
| API returns fewer rows than expected | Check company/date filters, refresh time, and pagination. |

The scope includes posted purchase invoices with purchase invoice header/line records. It excludes unposted invoices, comment lines, purchase credit memos, and vendor-journal invoices without those records. Material fields can be blank on non-item lines. Country uses the buying company's country; Plant uses the invoice line's location. These definitions should match the global team's requirements before delivery.

Documentation reviewed against the local implementation on 9 October 2026.
