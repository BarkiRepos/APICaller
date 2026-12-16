codeunit 50105 "Spendcube Extraction"
{
    // Job Queue runs this codeunit with the saved company-specific DEFAULT setup.
    trigger OnRun()
    var
        Setup: Record "Spendcube Setup";
    begin
        Setup.LockTable();
        Setup.Get('DEFAULT');
        if Setup."Job Queue Through Today" then begin
            Setup."End Date" := Today();
            Setup.Modify(true);
        end;
        Refresh(Setup);
    end;

    procedure Refresh(var Setup: Record "Spendcube Setup") RowCount: Integer
    var
        Header: Record "Purch. Inv. Header";
        Line: Record "Purch. Inv. Line";
        Row: Record "Spendcube Invoice Row";
        Buffer: Record "Spendcube Invoice Row" temporary;
        GLSetup: Record "General Ledger Setup";
        CompanyInfo: Record "Company Information";
        BatchID: Guid;
        ExistingID: Guid;
        ExtractedAt: DateTime;
    begin
        // Serialize refreshes and retain the previous snapshot if any operation fails.
        Setup.LockTable();
        Setup.Get(Setup.Code);
        Setup.TestField("Company Code");
        Setup.TestField("Start Date");
        Setup.TestField("End Date");
        if Setup."End Date" < Setup."Start Date" then
            Error('The end date must be on or after the start date.');
        GLSetup.Get();
        GLSetup.TestField("LCY Code");
        CompanyInfo.Get();
        BatchID := CreateGuid();
        ExtractedAt := CurrentDateTime();
        Row.LockTable();
        Header.SetRange("Posting Date", Setup."Start Date", Setup."End Date");
        if Header.FindSet() then
            repeat
                Line.SetRange("Document No.", Header."No.");
                Line.SetFilter(Type, '<>%1', Line.Type::" ");
                if Line.FindSet() then
                    repeat
                        BuildRow(Setup, GLSetup, CompanyInfo, Header, Line, Buffer);
                        if (not Setup."PO Invoices Only") or (Buffer."PO Number" <> '') then begin
                            Buffer."Refresh Batch ID" := BatchID;
                            Buffer."Extracted At" := ExtractedAt;
                            if Row.Get(Header."No.", Line."Line No.") then begin
                                ExistingID := Row.SystemId;
                                Row.TransferFields(Buffer);
                                Row.SystemId := ExistingID;
                                Row.Modify(true);
                            end else begin
                                Clear(Row);
                                Row.TransferFields(Buffer);
                                Row.Insert(true);
                            end;
                            RowCount += 1;
                        end;
                    until Line.Next() = 0;
            until Header.Next() = 0;

        // Remove stale rows only inside this refresh window. Earlier windows remain accessible.
        Row.Reset();
        Row.SetRange("Invoice Posting Date", Setup."Start Date", Setup."End Date");
        Row.SetFilter("Refresh Batch ID", '<>%1', BatchID);
        Row.DeleteAll(true);
        Setup."Last Refresh At" := ExtractedAt;
        Setup."Last Row Count" := RowCount;
        Setup.Modify(true);
    end;

    local procedure BuildRow(Setup: Record "Spendcube Setup"; GLSetup: Record "General Ledger Setup"; CompanyInfo: Record "Company Information"; Header: Record "Purch. Inv. Header"; Line: Record "Purch. Inv. Line"; var Row: Record "Spendcube Invoice Row" temporary)
    var
        Vendor: Record Vendor;
        ItemCategory: Record "Item Category";
        Location: Record Location;
        GLAccount: Record "G/L Account";
        ReceiptLine: Record "Purch. Rcpt. Line";
        ReceiptHeader: Record "Purch. Rcpt. Header";
        JobTask: Record "Job Task";
    begin
        Clear(Row);
        Row."Posted Document No." := Header."No.";
        Row."Vendor ID" := Header."Buy-from Vendor No.";
        Row."Vendor Name" := Header."Buy-from Vendor Name";
        Row."Invoice Posting Date" := Header."Posting Date";
        Row."Invoice Number" := Header."Vendor Invoice No.";
        if Row."Invoice Number" = '' then
            AddWarning(Row, 'Vendor invoice number missing; Posted Document No. is the BC identifier.');
        Row."Invoice Line Number" := Line."Line No.";
        Row."Invoice Line Description" := JoinDescription(Line.Description, Line."Description 2");
        Row."PO Number" := Line."Order No.";
        Row."PO Line Number" := Line."Order Line No.";
        // Receipt history is reliable even after the original purchase order is deleted.
        if (Line."Receipt No." <> '') and ReceiptLine.Get(Line."Receipt No.", Line."Receipt Line No.") then begin
            if Row."PO Number" = '' then
                Row."PO Number" := ReceiptLine."Order No.";
            if Row."PO Line Number" = 0 then
                Row."PO Line Number" := ReceiptLine."Order Line No.";
            Row."PO Line Description" := JoinDescription(ReceiptLine.Description, ReceiptLine."Description 2");
            Row."UOM PO" := ReceiptLine."Unit of Measure Code";
            if ReceiptHeader.Get(ReceiptLine."Document No.") then
                Row."PO Payment terms" := ReceiptHeader."Payment Terms Code";
        end;
        if Row."PO Number" = '' then
            AddWarning(Row, 'No purchase order link on this invoice line.')
        else
            if Row."PO Line Description" = '' then
                AddWarning(Row, 'PO detail/terms unavailable: no linked posted receipt.');

        Row."Material Type" := Format(Line.Type);
        if Line.Type = Line.Type::Item then begin
            Row."Material ID" := Line."No.";
            Row."Material Description" := Row."Invoice Line Description";
            Row."Material Category" := Line."Item Category Code";
            Row."Material Group" := Line."Item Category Code";
            if ItemCategory.Get(Line."Item Category Code") then
                Row."Material Group Name" := ItemCategory.Description;
        end;
        Row.Quantity := Line.Quantity;
        Row."UOM Invoice" := Line."Unit of Measure Code";
        Row."Unit Price" := Line."Direct Unit Cost";
        Row."Net Price" := Line.Quantity * Line."Direct Unit Cost";
        Row."Local Currency" := GLSetup."LCY Code";
        Row."Invoice Currency" := Header."Currency Code";
        if Row."Invoice Currency" = '' then
            Row."Invoice Currency" := GLSetup."LCY Code";
        Row."Invoice Amount" := Line.Amount;
        Row."Local Amount" := Line.Amount;
        if Header."Currency Code" <> '' then begin
            Header.TestField("Currency Factor");
            Row."Local Amount" := Line.Amount / Header."Currency Factor";
        end;
        Row."Local Amount" := Round(Row."Local Amount", GLSetup."Amount Rounding Precision");
        if Header."Prices Including VAT" then
            AddWarning(Row, 'Unit Price/Net Price follow VAT-inclusive invoice pricing; Invoice Amount/Local Amount exclude VAT.');
        if Setup."Convert to USD" then begin
            ClearLastError();
            if TryConvertUSD(GLSetup."LCY Code", Header."Posting Date", Row."Local Amount", Row.Amount) then
                Row."USD Amount Available" := true
            else
                AddWarning(Row, 'USD conversion unavailable: ' + GetLastErrorText());
        end else
            AddWarning(Row, 'USD conversion disabled.');

        Row.Category := DimensionCode(Line."Dimension Set ID", Setup."Category Dimension");
        Row."Sub-Category" := DimensionCode(Line."Dimension Set ID", Setup."Subcategory Dimension");
        Row.Commodity := DimensionCode(Line."Dimension Set ID", Setup."Commodity Dimension");
        Row."Document Date" := Header."Document Date";
        Row."Payment Method" := Header."Payment Method Code";
        if Vendor.Get(Header."Buy-from Vendor No.") then
            Row."Vendor Payment terms" := Vendor."Payment Terms Code";
        Row."Payment Date" := ClosingPaymentDate(Header);
        Row."Posting Date" := Header."Posting Date";
        Row.Segment := DimensionCode(Line."Dimension Set ID", Setup."Segment Dimension");
        Row."Company Code" := Setup."Company Code";
        Row."Company Name" := CompanyInfo.Name;
        Row.Country := CompanyInfo."Country/Region Code";
        Row.Plant := Line."Location Code";
        if Location.Get(Line."Location Code") then
            Row."Plant Name" := Location.Name;
        if Setup."Shipment Method as Incoterms" then
            Row.Incoterms := Header."Shipment Method Code";
        Row."Contract ID" := DimensionCode(Line."Dimension Set ID", Setup."Contract Dimension");
        Row."Cost Account Number" := DimensionCode(Line."Dimension Set ID", Setup."Cost Account Dimension");
        Row."Cost Account Name" := DimensionName(Setup."Cost Account Dimension", Row."Cost Account Number");
        Row."Profit Center Code" := DimensionCode(Line."Dimension Set ID", Setup."Profit Center Dimension");
        Row."Profit Center Name" := DimensionName(Setup."Profit Center Dimension", Row."Profit Center Code");
        if Line.Type = Line.Type::"G/L Account" then begin
            Row."G/L Account" := Line."No.";
            if GLAccount.Get(Line."No.") then begin
                Row."GL Account Description" := GLAccount.Name;
            end;
        end else
            AddWarning(Row, 'G/L account unavailable for non-G/L lines; no posting-setup guess is exported.');
        Row."Cost Account Type" := DimensionCode(Line."Dimension Set ID", Setup."Cost Account Type Dimension");
        Row."WBS Element" := DimensionCode(Line."Dimension Set ID", Setup."WBS Dimension");
        Row."WBS Description" := DimensionName(Setup."WBS Dimension", Row."WBS Element");
        if (Setup."WBS Dimension" = '') and (Line."Job No." <> '') then begin
            Row."WBS Element" := Line."Job No." + '/' + Line."Job Task No.";
            if JobTask.Get(Line."Job No.", Line."Job Task No.") then
                Row."WBS Description" := JobTask.Description;
        end;
        if (Setup."Segment Dimension" = '') or (Setup."Profit Center Dimension" = '') or
           (Setup."Category Dimension" = '') or (Setup."Subcategory Dimension" = '') or
           (Setup."Commodity Dimension" = '') or (Setup."Contract Dimension" = '') or
           (Setup."Cost Account Dimension" = '') then
            AddWarning(Row, 'Some taxonomy/organization/contract dimension mappings are not configured.');
        if Row."Payment Date" = 0D then
            AddWarning(Row, 'Payment Date unavailable: unpaid, partial payment, or no verified closing payment.');
        if Header.Cancelled then
            AddWarning(Row, 'Cancelled invoice included; credit memos are outside this invoice-only extraction.');
        if Header."Prepayment Invoice" then
            AddWarning(Row, 'Prepayment invoice included; reconcile against final invoices to avoid double counting.');
        ValidateImportantFields(Row);
    end;

    local procedure JoinDescription(Description: Text; Description2: Text): Text[250]
    begin
        if Description2 = '' then
            exit(CopyStr(Description, 1, 250));
        exit(CopyStr(Description + ' ' + Description2, 1, 250));
    end;

    local procedure DimensionCode(SetID: Integer; Code: Code[20]): Text[100]
    var
        Entry: Record "Dimension Set Entry";
    begin
        if (Code <> '') and Entry.Get(SetID, Code) then
            exit(Entry."Dimension Value Code");
        exit('');
    end;

    local procedure DimensionName(Code: Code[20]; Value: Text): Text[100]
    var
        DimensionValue: Record "Dimension Value";
    begin
        if (Code <> '') and (Value <> '') then
            if DimensionValue.Get(Code, Value) then
                exit(DimensionValue.Name);
        exit('');
    end;

    local procedure ClosingPaymentDate(Header: Record "Purch. Inv. Header"): Date
    var
        InvoiceEntry: Record "Vendor Ledger Entry";
        PaymentEntry: Record "Vendor Ledger Entry";
    begin
        // A settlement by credit memo is not a payment. Partial payments have no single date.
        if Header."Vendor Ledger Entry No." = 0 then
            exit(0D);
        if not InvoiceEntry.Get(Header."Vendor Ledger Entry No.") then
            exit(0D);
        if InvoiceEntry.Open or (InvoiceEntry."Closed by Entry No." = 0) then
            exit(0D);
        if PaymentEntry.Get(InvoiceEntry."Closed by Entry No.") then
            if (PaymentEntry."Document Type" = PaymentEntry."Document Type"::Payment) and
               (not PaymentEntry.Reversed) and (PaymentEntry."Vendor No." = InvoiceEntry."Vendor No.") then
                exit(PaymentEntry."Posting Date");
        exit(0D);
    end;

    [TryFunction]
    local procedure TryConvertUSD(LocalCurrency: Code[10]; PostingDate: Date; LocalAmount: Decimal; var AmountUSD: Decimal)
    var
        ExchangeRate: Record "Currency Exchange Rate";
        Currency: Record Currency;
    begin
        if LocalCurrency = 'USD' then begin
            AmountUSD := Round(LocalAmount, 0.01);
            exit;
        end;
        Currency.Get('USD');
        AmountUSD := ExchangeRate.ExchangeAmtLCYToFCY(PostingDate, 'USD', LocalAmount, ExchangeRate.ExchangeRate(PostingDate, 'USD'));
        AmountUSD := Round(AmountUSD, Currency."Amount Rounding Precision");
    end;

    local procedure AddWarning(var Row: Record "Spendcube Invoice Row" temporary; Warning: Text)
    begin
        if Row."Data Warnings" <> '' then
            Warning := Row."Data Warnings" + ' | ' + Warning;
        Row."Data Warnings" := CopyStr(Warning, 1, MaxStrLen(Row."Data Warnings"));
    end;

    local procedure ValidateImportantFields(var Row: Record "Spendcube Invoice Row" temporary)
    var
        RowRef: RecordRef;
        ValueField: FieldRef;
        ColumnNo: Integer;
        MissingFields: Text;
        IsMissing: Boolean;
        DateValue: Date;
        IntegerValue: Integer;
    begin
        RowRef.GetTable(Row);
        for ColumnNo := 1 to 49 do
            // Optional in the supplied template: Material Type/Category and taxonomy.
            if not (ColumnNo in [12, 13, 24, 25, 26]) then begin
                ValueField := RowRef.Field(ColumnNo);
                IsMissing := false;
                case ValueField.Type of
                    FieldType::Text:
                        IsMissing := Format(ValueField.Value) = '';
                    FieldType::Date:
                        begin
                            DateValue := ValueField.Value;
                            IsMissing := DateValue = 0D;
                        end;
                    FieldType::Integer:
                        begin
                            IntegerValue := ValueField.Value;
                            IsMissing := IntegerValue = 0;
                        end;
                end;
                if (ColumnNo = 23) and (not Row."USD Amount Available") then
                    IsMissing := true;
                if IsMissing then begin
                    if MissingFields <> '' then
                        MissingFields += ', ';
                    MissingFields += ValueField.Name;
                end;
            end;
        if MissingFields <> '' then
            AddWarning(Row, 'Important template fields unavailable/not applicable: ' + MissingFields);
    end;

    procedure ExportExcel(Setup: Record "Spendcube Setup")
    var
        Row: Record "Spendcube Invoice Row";
        Excel: Record "Excel Buffer" temporary;
        RowRef: RecordRef;
        FieldRef: FieldRef;
        ColumnNo: Integer;
    begin
        Setup.TestField("Start Date");
        Setup.TestField("End Date");
        if Setup."End Date" < Setup."Start Date" then
            Error('The end date must be on or after the start date.');
        Row.SetRange("Invoice Posting Date", Setup."Start Date", Setup."End Date");
        if Setup."PO Invoices Only" then
            Row.SetFilter("PO Number", '<>%1', '');
        if Row.IsEmpty() then
            Error('No extracted rows in this date range. Refresh invoice data first.');
        RowRef.GetTable(Row);
        Excel.NewRow();
        for ColumnNo := 1 to 49 do begin
            FieldRef := RowRef.Field(ColumnNo);
            // Field names are invariant; captions can be translated by the user's language.
            if ColumnNo = 18 then
                Excel.AddColumn('Unit Price ', false, '', true, false, false, '', Excel."Cell Type"::Text)
            else
                Excel.AddColumn(FieldRef.Name, false, '', true, false, false, '', Excel."Cell Type"::Text);
        end;
        if Row.FindSet() then
            repeat
                Excel.NewRow();
                RowRef.GetTable(Row);
                for ColumnNo := 1 to 49 do begin
                    FieldRef := RowRef.Field(ColumnNo);
                    if (ColumnNo = 23) and (not Row."USD Amount Available") then
                        Excel.AddColumn('', false, 'USD conversion unavailable; review Extraction Warnings.', false, false, false, '', Excel."Cell Type"::Text)
                    else
                        AddExcelCell(Excel, FieldRef);
                end;
            until Row.Next() = 0;
        Excel.CreateNewBook('Invoice Data');
        Excel.WriteSheet('', CompanyName(), UserId());
        // A separate sheet keeps the 49 requested columns unchanged and exposes data gaps.
        Excel.DeleteAll();
        Excel.ClearNewRow();
        Excel.NewRow();
        Excel.AddColumn('Posted Document No.', false, '', true, false, false, '', Excel."Cell Type"::Text);
        Excel.AddColumn('Invoice Line Number', false, '', true, false, false, '', Excel."Cell Type"::Text);
        Excel.AddColumn('Invoice Currency', false, '', true, false, false, '', Excel."Cell Type"::Text);
        Excel.AddColumn('Invoice Amount (excluding VAT)', false, '', true, false, false, '', Excel."Cell Type"::Text);
        Excel.AddColumn('Extracted At', false, '', true, false, false, '', Excel."Cell Type"::Text);
        Excel.AddColumn('Data Warnings', false, '', true, false, false, '', Excel."Cell Type"::Text);
        Row.FindSet();
        repeat
            Excel.NewRow();
            Excel.AddColumn(Row."Posted Document No.", false, '', false, false, false, '', Excel."Cell Type"::Text);
            Excel.AddColumn(Row."Invoice Line Number", false, '', false, false, false, '0', Excel."Cell Type"::Number);
            Excel.AddColumn(Row."Invoice Currency", false, '', false, false, false, '', Excel."Cell Type"::Text);
            Excel.AddColumn(Row."Invoice Amount", false, '', false, false, false, '0.00', Excel."Cell Type"::Number);
            Excel.AddColumn(Format(Row."Extracted At", 0, 9), false, '', false, false, false, '', Excel."Cell Type"::Text);
            Excel.AddColumn(Row."Data Warnings", false, '', false, false, false, '', Excel."Cell Type"::Text);
        until Row.Next() = 0;
        Excel.SelectOrAddSheet('Extraction Warnings');
        Excel.WriteSheet('', CompanyName(), UserId());
        Excel.CloseBook();
        Excel.SetFriendlyFilename('Spendcube_PO_Invoices');
        Excel.OpenExcel();
    end;

    local procedure AddExcelCell(var Excel: Record "Excel Buffer" temporary; Field: FieldRef)
    var
        DateValue: Date;
    begin
        case Field.Type of
            FieldType::Date:
                begin
                    DateValue := Field.Value;
                    if DateValue = 0D then
                        Excel.AddColumn('', false, '', false, false, false, '', Excel."Cell Type"::Text)
                    else
                        Excel.AddColumn(DateValue, false, '', false, false, false, 'yyyy-mm-dd', Excel."Cell Type"::Date);
                end;
            FieldType::Decimal:
                Excel.AddColumn(Field.Value, false, '', false, false, false, '0.00###', Excel."Cell Type"::Number);
            FieldType::Integer:
                begin
                    if Format(Field.Value) = '0' then
                        Excel.AddColumn('', false, '', false, false, false, '', Excel."Cell Type"::Text)
                    else
                        Excel.AddColumn(Field.Value, false, '', false, false, false, '0', Excel."Cell Type"::Number);
                end;
            else
                Excel.AddColumn(Field.Value, false, '', false, false, false, '', Excel."Cell Type"::Text);
        end;
    end;
}
