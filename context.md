# APICaller Extension Context

## Purpose

APICaller is a Microsoft Dynamics 365 Business Central AL extension for configuring and executing HTTP APIs. It also provides Azure OpenAI-assisted public API discovery, read-only finance queries and Azure finance analysis, document OCR through Azure Content Understanding, configuration copying, response previews, and Spendcube posted purchase invoice extraction.

## Project

- App: `APICaller`, publisher `Barki Solutions`, version `1.0.0.0`
- Target: Business Central OnPrem, platform/application `27.0.0.0`, AL runtime `16.0`
- Object ID range: `50100`-`50149`
- AL source files are under `src/src/`.
- Build in VS Code with the AL package/build command. The Spendcube update compiled successfully using local BC 28.x symbols; the manifest targets BC 27, which still requires matching-symbol and live validation. The compiled review package is `build/APICaller_Spendcube_1.0.0.0.app`; it has not been deployed.

## User Setup

1. Open an API Configuration Card.
2. Choose **KI-Suche einrichten** and configure the Azure endpoint, deployment name, and API key. The setup record uses code `DEFAULT`.
3. The key is stored in Business Central Isolated Storage, encrypted when platform encryption is enabled. It is not stored in a plain table field.
4. The current endpoint builder accepts either a resource base URL or an OpenAI v1 base URL. It sends requests to `/openai/v1/chat/completions`, adding `/openai/v1` when it is not already present. The deployment is sent as the request body's `model` value. The legacy API Version field remains in the setup table but is not used by the v1 request and is hidden from the setup page.
5. Outbound HTTP requests must be enabled for the extension and allowed by the BC service/network configuration.

## Finance Chat

Open **Finanz-Chat öffnen** from an API Configuration Card. Enter a natural-language question and choose **Frage senden**. Azure OpenAI classifies the question into a small allowlist; the finance data query itself is performed locally by AL. Customer and ledger records are not added to this classification prompt. The separate Azure finance analysis action sends actual finance data after user confirmation, as described below.

Supported intents:

- `open_invoices`: Open customer ledger entries whose document type is Invoice, with a positive remaining amount in local currency. The list shows up to the requested count (default 10, maximum 20); the summary includes the total number and remaining amount across all matches.
- `revenue`: Sum of `Sales (LCY)` on customer ledger entries for the requested posting-date period. Supported periods are current month, last month, year to date, last year, and all time. The default is the current month. Period boundaries use Business Central WorkDate(); current month and year-to-date periods end at the work date. This is booked net sales in local currency, not a profitability analysis.
- `customer_balances`: Customers with positive `Balance (LCY)`, ranked by balance. The requested row count defaults to 10 and is capped at 20.
- `item_stock`, `inventory_value`: Inventory-type items, with quantities in each item's base unit and actual/expected value in local currency. Optional literal item-number/description and exact location-code parameters are supported.
- `out_of_stock`, `negative_stock`: Inventory-type items whose quantity at the work date is exactly zero or negative.
- Other intents return a message listing the supported finance topics.

Results are rendered in an embedded list backed by a temporary AL table. They are not persisted as chat history. The list can contain invoice rows, customer balance rows, or a single revenue summary row.

The finance chat is read-only. It does not post transactions, modify customer data, pay invoices, or execute arbitrary SQL/AL code. The AI response is used only to select an allowlisted intent and reporting parameters.

## Public API Discovery

The **Öffentliche API suchen** action on the API Configuration Card uses Azure OpenAI to create search keywords and select a matching entry from the public APIs.guru catalog. It then reads that entry's OpenAPI specification, selects a listed GET route, and asks for confirmation before updating the current API configuration. It does not silently create a new configuration. Authentication and required API parameters still need review by the user.

## Generic API Configuration and Execution

- `API Config Header` stores the base URL, endpoint, HTTP method, authentication configuration, request content type/body, result root path, and enabled state.
- `API Config Param` stores query and header parameters.
- `API Config Field` stores JSON paths and display column names for response extraction.
- API secrets are stored in Isolated Storage using a GUID key.
- `API Caller.Execute` builds and sends the configured HTTP request. Successful JSON responses are saved to API Result Header/Line records, and the raw response is kept in a BLOB for download.
- If response fields are not configured, the app discovers JSON fields and adds field mappings to the current API configuration. Existing mappings are retained.

## Main AL Objects

| Object ID | Object name | Responsibility |
| --- | --- | --- |
| 50100 | `API Config Header` table | Main API configuration and API secret/request-body helpers |
| 50101 | `API Config Param` table | Query and header parameter rows |
| 50102 | `API Config Field` table | JSON response field mappings |
| 50103-50104 | API result tables | Stored response headers and result lines |
| 50105 | `AI Discovery Setup` table | Azure endpoint, deployment, and secret reference |
| 50100 | `API Caller` codeunit | Execute configured APIs and parse/store JSON responses |
| 50101 | `AI API Discovery` codeunit | Public API discovery and Azure question classification |
| 50102 | `AI Finance Chat` codeunit | Read-only finance queries and temporary result rows |
| 50106 | `AI Discovery Setup` page | Configure Azure AI access |
| 50107 | `AI Finance Chat` page | Finance chat interface |
| 50108 | `AI Finance Chat Result` table | Temporary/chat result data schema |
| 50109 | `AI Finance Chat Results` page | Embedded finance result list |

Page and permissionset objects are also defined in `src/src/Pages.al` and `src/src/Permissions.al`.

## Permissions and Deployment Notes

The `API CALLER` permission set grants access to the extension's configuration/results, execution codeunits, and read-only access to Customer and Cust. Ledger Entry data. Assign the updated permission set to users who need the chat. After publishing an updated extension, verify the assigned permission set and Azure HTTP-call permission in the target BC environment.

## Important Source Files

- `src/src/AIFinanceChat.al`: Chat page, temporary result table/list, and finance query logic.
- `src/src/AIDiscovery.al`: Azure OpenAI setup, v1 chat-completion requests, finance-question classification, and public API discovery.
- `src/src/APICaller.al`: Generic HTTP request construction and response parsing.
- `src/src/ConfigTables.al`: API configuration, parameter, and field tables.
- `src/src/Pages.al`: API configuration and result pages/actions.
- `src/src/Permissions.al`: Extension permission set.
- `src/src/Enums.al`: HTTP method, authentication, and parameter enums.
- `app.json`: App identity, BC version/runtime, target, and object ID range.

## Azure Finance Analysis

The finance chat also provides **Finanzdaten mit Azure auswerten**. This action asks for confirmation before sending the question, revenue metrics, open-invoice totals, positive customer-balance totals, inventory summary, and invoice/customer/item details to Azure. Details include invoice numbers, customer numbers and names, due dates, item numbers/descriptions, base-unit quantities, and actual/expected costs in local currency. The selected detail count defaults to 10 and is limited to 1-20 invoices, 1-20 customers, and 1-20 items. Inventory details are the first matching items in item-number order, not a ranking; the inventory summary covers all matching inventory-type items.

The selected period filters revenue; open invoices and customer balances are calculated independently of that period. Azure returns a summary and findings, with up to 20 findings displayed as temporary result rows. Preserve the distinction between question-only classification and this data-transmitting analysis action.

## Document OCR

Use **OCR einrichten** from the configuration card to configure the company setup record `DEFAULT`: Azure Content Understanding endpoint, analyzer ID, API version, and API key. Source defaults are analyzer `prebuilt-read` and API version `2026-06-01-preview`; these are implementation defaults, not independently verified service availability.

**Dokument per OCR lesen** uploads a document and posts its binary stream to `/contentunderstanding/analyzers/{analyzerId}:analyzeBinary?api-version={apiVersion}` using `Ocp-Apim-Subscription-Key`. The file picker offers PDF, PNG, JPEG, and TIFF, plus an all-files option. Uploaded document content is sent to Azure.

The code polls the returned `Operation-Location` up to 40 times with two-second sleeps. Initial submission uses a 120-second HTTP timeout; each poll uses 60 seconds. Results and failures use the shared API Result Header/Line tables. When the configuration root path is empty, OCR uses `result.contents` without persisting that default. In addition to mapped JSON fields, content-item `markdown` is split into 2,048-character `OCR-Text` lines at column numbers starting from 1001.

## Configuration Tools and Result Previews

- **Konfiguration kopieren** copies the header, request body, parameters, mappings, and secret to a new configuration. The new secret receives an independent GUID reference. Result history is not copied.
- **Felder aus Antwort zerlegen** reads the latest successful stored response, replaces field mappings, and rebuilds that result's mapped lines. Existing mappings require confirmation in the page action. Discovery limits are 400 fields, depth 10, five items per nested array, and 20 top-level rows sampled. OCR text columns numbered 1000 or higher remain intact.
- Result lines store a 2,048-character `Value`. Longer generic extracted values retain the complete content in a UTF-8 `Full Value` BLOB. Preview and full-value pages read this BLOB and allow text download.

## Additional Objects and Source Files

Object IDs are scoped by object type; tables, pages, and codeunits can share IDs.

| Source | Objects / responsibility |
| --- | --- |
| `src/src/OCR.al` | Table/page 50110 `OCR Setup`, codeunit 50103 `OCR Reader`; document submission, polling, and storage |
| `src/src/ConfigTools.al` | Codeunit 50104 `API Config Mgt`, page 50111 `API Config Copy`; copying and mapping rebuild |
| `src/src/ResultPreview.al` | Pages 50112 `API Result Line Preview`, 50113 `API Result Value`; full-value preview/download |
| `src/src/Pages.al` | Pages 50100-50105; configuration list/card, parameter/mapping subpages, result list/lines |
| `src/src/Enums.al` | Enums 50100 HTTP method, 50101 authentication, 50102 parameter type, 50103 finance period |
| `src/src/Permissions.al` | Assignable permission set 50100 `API CALLER`, including OCR/tools/preview objects |
| `Translations/APICaller.g.xlf` | Generated translation content |
| `.vscode/launch.json` | Local publish/debug configuration |

## Implementation Details and Development Guidance

- Supported methods: GET, POST, PUT, PATCH, DELETE. Authentication: None, Basic, Bearer, API Key in a configurable header (default `X-API-Key`). Nonempty request bodies are attached for POST, PUT, and PATCH. Query names/values are URI-escaped. Generic execution uses a 60-second timeout.
- Result lines represent individual cells, keyed by entry number, row number, and column number. Arrays selected by the result root path produce rows; other JSON roots produce one row. Enabled mappings select paths relative to each row.
- HTTP success and parsing success are separate. Invalid JSON or a missing result root sets an error message without resetting the HTTP success flag; inspect both when diagnosing results.
- Secrets use company-scoped Isolated Storage. Storage is encrypted only when platform encryption is enabled. Parameter values, request bodies, raw responses, and result values are ordinary application data.
- Deleting a configuration through its trigger removes parameters, mappings, and its isolated secret, but retains result history. Deleting a result header through its trigger removes its lines. AI/OCR setup deletion removes the associated isolated secret.
- Preserve transaction boundaries: page actions save/commit before outbound HTTP calls. Execution and OCR actions commit result records before raising user-facing errors so failures remain available.
- Keep object IDs within 50100-50149 and update `Permissions.al` for new objects/data access. Preserve UTF-8 BLOB storage, finance intent allowlists, read-only finance queries, and the confirmation before sending finance records to Azure.
- Build using the VS Code AL package command with symbols compatible with `app.json`. Publish/debug through the configured launch environment. No AL test codeunits were found in the reviewed source; validate affected workflows in Business Central when changing code.

## Inventory Queries

Examples: `Wie hoch ist der Bestand von Artikel 1000?`, `Wie hoch ist der Lagerwert?`, `Zeige Artikel ohne Bestand`, `Welche Artikel haben negativen Bestand?`, `Bestand von Artikel 1000 am Lagerort BLAU`.

The classifier returns additional literal `item` and `location` strings. Exact item numbers take precedence; otherwise descriptions are searched case-insensitively by substring. Location codes are validated against Location. AI parameters are never passed as executable BC filter expressions. Only inventory-type items are included, including blocked items. Displayed details default to 10 and are capped at 20; totals cover all matches. Quantities across different items/base units are not summed.

Inventory is the Item Inventory FlowField filtered through `WorkDate()` and optionally by location. Actual and expected values are net sums of Value Entry `Cost Amount (Actual)` and `Cost Amount (Expected)` through the work date by posting date, including outbound entries and cost adjustments. Both are shown separately; the summary also gives their combined value. The result Amount field contains actual value, while new result fields show item number, quantity, base unit, expected cost, and location. These are posted inventory values, dependent on cost adjustment; no reservation/availability calculation or reconciliation to G/L is performed. Historical-date queries and inventory rankings are not supported. The revenue-period selector does not change the inventory cutoff.

`API CALLER` additionally grants read access to Item, Item Ledger Entry, Value Entry, and Location. Standard question classification sends only the question to Azure; inventory records are calculated locally. The separate Azure analysis includes bounded inventory details after its updated confirmation.

## Spendcube PO Invoice Extraction

The Spendcube tool implements all 49 fields from the supplied `Purchase order invoice data template.xlsx`. User-selected scope is all posted purchase invoice lines, with optional PO-only filtering. Comment lines are excluded. Credit memos and unposted/vendor-journal invoices are outside scope. Missing/unmapped fields are flagged, not invented.

- `src/src/Spendcube.al`: tables 50111 `Spendcube Setup`, 50112 `Spendcube Invoice Row`; pages 50114 setup, 50115 review list, 50116 read-only API.
- `src/src/SpendcubeExtraction.al`: codeunit 50105 `Spendcube Extraction`, called manually or through the Job Queue. Atomic date-window refreshes upsert stable row IDs and remove stale rows within that window. Scheduled runs can advance End Date to Today while retaining Start Date.
- `src/src/SpendcubePermissions.al`: independent permission set 50101 `SPENDCUBE EXTRACT`, with read access to purchase history/masters and write access to extension staging/setup.
- `docs/Spendcube.md`: complete field mappings, assumptions, setup, scheduling, API consumption, and sandbox acceptance cases.
- `docs/Spendcube-User-Guide.md`: step-by-step instructions for users, including setup, refresh, review, Excel export, scheduling, and troubleshooting.
- `docs/spendcube-fields.json`: exact 49-column names, order, API names, importance flags, and mapping metadata.
- `tests/test_spendcube_contract.py`: external workbook/schema/export/API contract check; not a live BC integration test.

Excel export creates `Invoice Data` with the 49 requested columns and a separate `Extraction Warnings` sheet. LCY amounts exclude VAT and use the posted invoice currency factor; USD uses posting-date BC rates with an explicit availability flag. Unit Price/Net Price retain invoice currency and invoice pricing basis; Net Price follows the template's Quantity × Unit Price definition before discounts. Company-specific classification dimensions are configurable. Incoterms requires explicit shipment-method equivalence opt-in. PO descriptions/UOM/terms use posted receipt snapshots. G/L accounts are exact only for G/L lines. Payment date is a verified closing payment date, not a full application history.

The API is `/api/barki/spendcube/v1.0/companies({companyId})/poInvoiceLines` relative to the BC API base. It reads stored rows and allows no writes. Consumers must page through all results, inspect warnings/USD availability, and use full date-window replacement pulls because staging deletions have no tombstones. This tool makes no outbound calls or Azure data transfers. See the Spendcube guide before configuring a production feed.

Last reviewed against local source: 2026-10-09. The inventory extension compiled successfully with the installed AL compiler and local symbols (28.x). No deployment or live Business Central/API/Azure verification was performed; the manifest still targets BC 27, so a build against BC 27 symbols remains necessary for that target.
