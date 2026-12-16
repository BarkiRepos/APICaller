table 50111 "Spendcube Setup"
{
    DataClassification = CustomerContent;
    fields
    {
        field(1; "Code"; Code[10]) {  }
        field(2; "Company Code"; Text[100]) {  }
        field(3; "Start Date"; Date) {  }
        field(4; "End Date"; Date) {  }
        field(5; "PO Invoices Only"; Boolean) { InitValue = false; }
        field(6; "Convert to USD"; Boolean) { InitValue = true; }
        field(7; "Segment Dimension"; Code[20]) { TableRelation = Dimension; }
        field(8; "Profit Center Dimension"; Code[20]) { TableRelation = Dimension; }
        field(9; "Category Dimension"; Code[20]) { TableRelation = Dimension; }
        field(10; "Subcategory Dimension"; Code[20]) { TableRelation = Dimension; }
        field(11; "Commodity Dimension"; Code[20]) { TableRelation = Dimension; }
        field(12; "Contract Dimension"; Code[20]) { TableRelation = Dimension; }
        field(13; "Cost Account Dimension"; Code[20]) { TableRelation = Dimension; }
        field(14; "WBS Dimension"; Code[20]) { TableRelation = Dimension; }
        field(15; "Last Refresh At"; DateTime) { Editable = false; }
        field(16; "Last Row Count"; Integer) { Editable = false; }
        field(17; "Cost Account Type Dimension"; Code[20]) { TableRelation = Dimension; }
        field(18; "Shipment Method as Incoterms"; Boolean) { InitValue = false; }
        field(19; "Job Queue Through Today"; Boolean) { InitValue = true; }
    }
    keys { key(PK; Code) { Clustered = true; } }
}

table 50112 "Spendcube Invoice Row"
{
    DataClassification = CustomerContent;
    fields
    {
        field(1; "Vendor ID"; Text[100]) { Caption = 'Vendor ID'; }
        field(2; "Vendor Name"; Text[100]) { Caption = 'Vendor Name'; }
        field(3; "Invoice Posting Date"; Date) { Caption = 'Invoice Posting Date'; }
        field(4; "Invoice Number"; Text[100]) { Caption = 'Invoice Number'; }
        field(5; "Invoice Line Number"; Integer) { Caption = 'Invoice Line Number'; }
        field(6; "Invoice Line Description"; Text[250]) { Caption = 'Invoice Line Description'; }
        field(7; "PO Number"; Text[100]) { Caption = 'PO Number'; }
        field(8; "PO Line Number"; Integer) { Caption = 'PO Line Number'; }
        field(9; "PO Line Description"; Text[250]) { Caption = 'PO Line Description'; }
        field(10; "Material ID"; Text[100]) { Caption = 'Material ID'; }
        field(11; "Material Description"; Text[250]) { Caption = 'Material Description'; }
        field(12; "Material Type"; Text[100]) { Caption = 'Material Type'; }
        field(13; "Material Category"; Text[100]) { Caption = 'Material Category'; }
        field(14; "Material Group"; Text[100]) { Caption = 'Material Group'; }
        field(15; "Material Group Name"; Text[100]) { Caption = 'Material Group Name'; }
        field(16; "Quantity"; Decimal) { Caption = 'Quantity'; }
        field(17; "UOM Invoice"; Text[100]) { Caption = 'UOM Invoice'; }
        field(18; "Unit Price"; Decimal) { Caption = 'Unit Price '; }
        field(19; "Net Price"; Decimal) { Caption = 'Net Price'; }
        field(20; "UOM PO"; Text[100]) { Caption = 'UOM PO'; }
        field(21; "Local Currency"; Text[100]) { Caption = 'Local Currency'; }
        field(22; "Local Amount"; Decimal) { Caption = 'Local Amount'; }
        field(23; "Amount"; Decimal) { Caption = 'Amount'; }
        field(24; "Category"; Text[100]) { Caption = 'Category'; }
        field(25; "Sub-Category"; Text[100]) { Caption = 'Sub-Category'; }
        field(26; "Commodity"; Text[100]) { Caption = 'Commodity'; }
        field(27; "Document Date"; Date) { Caption = 'Document Date'; }
        field(28; "Payment Method"; Text[100]) { Caption = 'Payment Method'; }
        field(29; "PO Payment terms"; Text[100]) { Caption = 'PO Payment terms'; }
        field(30; "Vendor Payment terms"; Text[100]) { Caption = 'Vendor Payment terms'; }
        field(31; "Payment Date"; Date) { Caption = 'Payment Date'; }
        field(32; "Posting Date"; Date) { Caption = 'Posting Date'; }
        field(33; "Segment"; Text[100]) { Caption = 'Segment'; }
        field(34; "Company Code"; Text[100]) { Caption = 'Company Code'; }
        field(35; "Company Name"; Text[100]) { Caption = 'Company Name'; }
        field(36; "Country"; Text[100]) { Caption = 'Country'; }
        field(37; "Plant"; Text[100]) { Caption = 'Plant'; }
        field(38; "Plant Name"; Text[100]) { Caption = 'Plant Name'; }
        field(39; "Incoterms"; Text[100]) { Caption = 'Incoterms'; }
        field(40; "Contract ID"; Text[100]) { Caption = 'Contract ID'; }
        field(41; "Cost Account Number"; Text[100]) { Caption = 'Cost Account Number'; }
        field(42; "Cost Account Name"; Text[100]) { Caption = 'Cost Account Name'; }
        field(43; "Profit Center Code"; Text[100]) { Caption = 'Profit Center Code'; }
        field(44; "Profit Center Name"; Text[100]) { Caption = 'Profit Center Name'; }
        field(45; "G/L Account"; Text[100]) { Caption = 'G/L Account'; }
        field(46; "GL Account Description"; Text[250]) { Caption = 'GL Account Description'; }
        field(47; "Cost Account Type"; Text[100]) { Caption = 'Cost Account Type'; }
        field(48; "WBS Element"; Text[100]) { Caption = 'WBS Element'; }
        field(49; "WBS Description"; Text[250]) { Caption = 'WBS Description'; }
        field(50; "Posted Document No."; Code[20]) { }
        field(51; "Invoice Currency"; Code[10]) { }
        field(52; "Invoice Amount"; Decimal) { }
        field(53; "USD Amount Available"; Boolean) { }
        field(54; "Data Warnings"; Text[2048]) { }
        field(55; "Extracted At"; DateTime) { }
        field(56; "Refresh Batch ID"; Guid) { }
    }
    keys
    {
        key(PK; "Posted Document No.", "Invoice Line Number") { Clustered = true; }
        key(PostingDate; "Invoice Posting Date") { }
    }
}

page 50114 "Spendcube Setup"
{
    PageType = Card;
    SourceTable = "Spendcube Setup";
    ApplicationArea = All;
    UsageCategory = Administration;
    Caption = 'Spendcube PO Invoice Extraction';
    layout
    {
        area(Content)
        {
            group(Settings)
            {
                field("Company Code"; Rec."Company Code") { ToolTip = 'Global Spendcube company identifier. Required before extraction.'; }
                field("Start Date"; Rec."Start Date") { ToolTip = 'Inclusive posting-date start of the refresh window.'; }
                field("End Date"; Rec."End Date") { ToolTip = 'Inclusive posting-date end of the refresh window. Extend this date for scheduled runs.'; }
                field("PO Invoices Only"; Rec."PO Invoices Only") { ToolTip = 'When enabled, include only lines with a purchase order reference.'; }
                field("Convert to USD"; Rec."Convert to USD") { ToolTip = 'Convert local amounts with BC exchange rates on the invoice posting date. Missing rates produce a warning and a blank USD Excel cell.'; }
                field("Segment Dimension"; Rec."Segment Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Profit Center Dimension"; Rec."Profit Center Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Category Dimension"; Rec."Category Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Subcategory Dimension"; Rec."Subcategory Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Commodity Dimension"; Rec."Commodity Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Contract Dimension"; Rec."Contract Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Cost Account Dimension"; Rec."Cost Account Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("WBS Dimension"; Rec."WBS Dimension") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Last Refresh At"; Rec."Last Refresh At") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Last Row Count"; Rec."Last Row Count") { ToolTip = 'Configure the mapping or review the extraction status.'; }
                field("Cost Account Type Dimension"; Rec."Cost Account Type Dimension") { ToolTip = 'Dimension supplying the global cost-account classification. Leave blank if there is no verified mapping.'; }
                field("Shipment Method as Incoterms"; Rec."Shipment Method as Incoterms") { ToolTip = 'Enable only when posted invoice shipment-method codes are the required Incoterms codes.'; }
                field("Job Queue Through Today"; Rec."Job Queue Through Today") { ToolTip = 'Scheduled runs automatically advance End Date to the current calendar date, while retaining the configured Start Date.'; }
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action(RefreshData)
            {
                Caption = 'Refresh invoice data';
                Image = Refresh;
                trigger OnAction()
                var
                    Extract: Codeunit "Spendcube Extraction";
                    RowCount: Integer;
                begin
                    CurrPage.SaveRecord();
                    RowCount := Extract.Refresh(Rec);
                    CurrPage.Update(false);
                    Message('%1 invoice lines extracted. Review Data Warnings before delivery.', RowCount);
                end;
            }
            action(ExportExcel)
            {
                Caption = 'Export template to Excel';
                Image = ExportToExcel;
                trigger OnAction()
                var
                    Extract: Codeunit "Spendcube Extraction";
                begin
                    CurrPage.SaveRecord();
                    Extract.ExportExcel(Rec);
                end;
            }
            action(ViewRows)
            {
                Caption = 'Review extracted rows';
                Image = List;
                RunObject = page "Spendcube Invoice Rows";
            }
        }
    }
    trigger OnOpenPage()
    begin
        if not Rec.Get('DEFAULT') then begin
            Rec.Init();
            Rec.Code := 'DEFAULT';
            Rec."Start Date" := CalcDate('<-1M>', WorkDate());
            Rec."End Date" := WorkDate();
            Rec.Insert(true);
        end;
    end;
}

page 50115 "Spendcube Invoice Rows"
{
    PageType = List;
    SourceTable = "Spendcube Invoice Row";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;
    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("Posted Document No."; Rec."Posted Document No.") { }
                field("Data Warnings"; Rec."Data Warnings") { }
                field("USD Amount Available"; Rec."USD Amount Available") { }
                field("Invoice Currency"; Rec."Invoice Currency") { }
                field("Invoice Amount"; Rec."Invoice Amount") { }
                field("Extracted At"; Rec."Extracted At") { }
                field("Vendor ID"; Rec."Vendor ID") { }
                field("Vendor Name"; Rec."Vendor Name") { }
                field("Invoice Posting Date"; Rec."Invoice Posting Date") { }
                field("Invoice Number"; Rec."Invoice Number") { }
                field("Invoice Line Number"; Rec."Invoice Line Number") { }
                field("Invoice Line Description"; Rec."Invoice Line Description") { }
                field("PO Number"; Rec."PO Number") { }
                field("PO Line Number"; Rec."PO Line Number") { }
                field("PO Line Description"; Rec."PO Line Description") { }
                field("Material ID"; Rec."Material ID") { }
                field("Material Description"; Rec."Material Description") { }
                field("Material Type"; Rec."Material Type") { }
                field("Material Category"; Rec."Material Category") { }
                field("Material Group"; Rec."Material Group") { }
                field("Material Group Name"; Rec."Material Group Name") { }
                field("Quantity"; Rec."Quantity") { }
                field("UOM Invoice"; Rec."UOM Invoice") { }
                field("Unit Price"; Rec."Unit Price") { }
                field("Net Price"; Rec."Net Price") { }
                field("UOM PO"; Rec."UOM PO") { }
                field("Local Currency"; Rec."Local Currency") { }
                field("Local Amount"; Rec."Local Amount") { }
                field("Amount"; Rec."Amount") { }
                field("Category"; Rec."Category") { }
                field("Sub-Category"; Rec."Sub-Category") { }
                field("Commodity"; Rec."Commodity") { }
                field("Document Date"; Rec."Document Date") { }
                field("Payment Method"; Rec."Payment Method") { }
                field("PO Payment terms"; Rec."PO Payment terms") { }
                field("Vendor Payment terms"; Rec."Vendor Payment terms") { }
                field("Payment Date"; Rec."Payment Date") { }
                field("Posting Date"; Rec."Posting Date") { }
                field("Segment"; Rec."Segment") { }
                field("Company Code"; Rec."Company Code") { }
                field("Company Name"; Rec."Company Name") { }
                field("Country"; Rec."Country") { }
                field("Plant"; Rec."Plant") { }
                field("Plant Name"; Rec."Plant Name") { }
                field("Incoterms"; Rec."Incoterms") { }
                field("Contract ID"; Rec."Contract ID") { }
                field("Cost Account Number"; Rec."Cost Account Number") { }
                field("Cost Account Name"; Rec."Cost Account Name") { }
                field("Profit Center Code"; Rec."Profit Center Code") { }
                field("Profit Center Name"; Rec."Profit Center Name") { }
                field("G/L Account"; Rec."G/L Account") { }
                field("GL Account Description"; Rec."GL Account Description") { }
                field("Cost Account Type"; Rec."Cost Account Type") { }
                field("WBS Element"; Rec."WBS Element") { }
                field("WBS Description"; Rec."WBS Description") { }
            }
        }
    }
}

page 50116 "Spendcube Invoice API"
{
    PageType = API;
    APIPublisher = 'barki';
    APIGroup = 'spendcube';
    APIVersion = 'v1.0';
    EntityName = 'poInvoiceLine';
    EntitySetName = 'poInvoiceLines';
    SourceTable = "Spendcube Invoice Row";
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    Editable = false;
    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field(id; Rec.SystemId) { }

                field(vendorId; Rec."Vendor ID") { }
                field(vendorName; Rec."Vendor Name") { }
                field(invoicePostingDate; Rec."Invoice Posting Date") { }
                field(invoiceNumber; Rec."Invoice Number") { }
                field(invoiceLineNumber; Rec."Invoice Line Number") { }
                field(invoiceLineDescription; Rec."Invoice Line Description") { }
                field(poNumber; Rec."PO Number") { }
                field(poLineNumber; Rec."PO Line Number") { }
                field(poLineDescription; Rec."PO Line Description") { }
                field(materialId; Rec."Material ID") { }
                field(materialDescription; Rec."Material Description") { }
                field(materialType; Rec."Material Type") { }
                field(materialCategory; Rec."Material Category") { }
                field(materialGroup; Rec."Material Group") { }
                field(materialGroupName; Rec."Material Group Name") { }
                field(quantity; Rec."Quantity") { }
                field(uomInvoice; Rec."UOM Invoice") { }
                field(unitPrice; Rec."Unit Price") { }
                field(netPrice; Rec."Net Price") { }
                field(uomPo; Rec."UOM PO") { }
                field(localCurrency; Rec."Local Currency") { }
                field(localAmount; Rec."Local Amount") { }
                field(amount; Rec."Amount") { }
                field(category; Rec."Category") { }
                field(subCategory; Rec."Sub-Category") { }
                field(commodity; Rec."Commodity") { }
                field(documentDate; Rec."Document Date") { }
                field(paymentMethod; Rec."Payment Method") { }
                field(poPaymentTerms; Rec."PO Payment terms") { }
                field(vendorPaymentTerms; Rec."Vendor Payment terms") { }
                field(paymentDate; Rec."Payment Date") { }
                field(postingDate; Rec."Posting Date") { }
                field(segment; Rec."Segment") { }
                field(companyCode; Rec."Company Code") { }
                field(companyName; Rec."Company Name") { }
                field(country; Rec."Country") { }
                field(plant; Rec."Plant") { }
                field(plantName; Rec."Plant Name") { }
                field(incoterms; Rec."Incoterms") { }
                field(contractId; Rec."Contract ID") { }
                field(costAccountNumber; Rec."Cost Account Number") { }
                field(costAccountName; Rec."Cost Account Name") { }
                field(profitCenterCode; Rec."Profit Center Code") { }
                field(profitCenterName; Rec."Profit Center Name") { }
                field(glAccount; Rec."G/L Account") { }
                field(glAccountDescription; Rec."GL Account Description") { }
                field(costAccountType; Rec."Cost Account Type") { }
                field(wbsElement; Rec."WBS Element") { }
                field(wbsDescription; Rec."WBS Description") { }
                field(postedDocumentNo; Rec."Posted Document No.") { }
                field(invoiceCurrency; Rec."Invoice Currency") { }
                field(invoiceAmount; Rec."Invoice Amount") { }
                field(usdAmountAvailable; Rec."USD Amount Available") { }
                field(dataWarnings; Rec."Data Warnings") { }
                field(extractedAt; Rec."Extracted At") { }
                field(lastModifiedAt; Rec."SystemModifiedAt") { }
            }
        }
    }
}
