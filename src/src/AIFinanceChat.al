table 50108 "AI Finance Chat Result"
{
    Caption = 'Finanz-Chat Ergebnis';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer) { }
        field(2; Category; Text[30]) { }
        field(3; "Reference No."; Code[20]) { }
        field(4; "Customer No."; Code[20]) { }
        field(5; "Customer Name"; Text[100]) { }
        field(6; "Due Date"; Date) { }
        field(7; Amount; Decimal) { }
        field(8; Description; Text[100]) { }
        field(9; "AI Finding"; Text[2048]) { }
        field(10; "AI Value"; Text[250]) { }
        field(11; "Item No."; Code[20]) { Caption = 'Artikelnr.'; }
        field(12; Quantity; Decimal) { Caption = 'Bestand'; DecimalPlaces = 0 : 5; }
        field(13; "Unit of Measure"; Code[10]) { Caption = 'Basiseinheit'; }
        field(14; "Expected Cost"; Decimal) { Caption = 'Erwarteter Lagerwert (MW)'; }
        field(15; "Location Code"; Code[10]) { Caption = 'Lagerort'; }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }
}

page 50109 "AI Finance Chat Results"
{
    PageType = ListPart;
    SourceTable = "AI Finance Chat Result";
    SourceTableTemporary = true;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(Results)
            {
                field(Category; Rec.Category) { }
                field("Reference No."; Rec."Reference No.") { }
                field("Customer No."; Rec."Customer No.") { }
                field("Customer Name"; Rec."Customer Name") { }
                field(Description; Rec.Description) { }
                field("Due Date"; Rec."Due Date") { }
                field(Amount; Rec.Amount) { }
                field("Item No."; Rec."Item No.") { }
                field(Quantity; Rec.Quantity) { }
                field("Unit of Measure"; Rec."Unit of Measure") { }
                field("Expected Cost"; Rec."Expected Cost") { }
                field("Location Code"; Rec."Location Code") { }
                field("AI Finding"; Rec."AI Finding") { }
                field("AI Value"; Rec."AI Value") { }
            }
        }
    }

    procedure LoadResults(var ResultRows: Record "AI Finance Chat Result" temporary)
    begin
        Rec.Copy(ResultRows, true);
        CurrPage.Update(false);
    end;
}

page 50107 "AI Finance Chat"
{
    Caption = 'Finanz-Chat';
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Tasks;

    layout
    {
        area(Content)
        {
            group(Chat)
            {
                Caption = 'Frage an den Finanz-Chat';
                field(QuestionText; QuestionText)
                {
                    Caption = 'Deine Frage';
                    MultiLine = true;
                    ToolTip = 'Zum Beispiel: Welche Rechnungen sind offen? Wie hoch ist der Bestand von Artikel 1000? Wie hoch ist der Lagerwert? Welche Artikel haben keinen Bestand?';
                }
                field(AnalysisPeriod; AnalysisPeriod)
                {
                    Caption = 'Umsatz-Zeitraum';
                }
                field(MaxRows; MaxRows)
                {
                    Caption = 'Maximale Detailzeilen';
                    MinValue = 1;
                    MaxValue = 20;
                }
                field(AnswerText; AnswerText)
                {
                    Caption = 'Zusammenfassung';
                    Editable = false;
                }
            }
            part(ResultPart; "AI Finance Chat Results")
            {
                Caption = 'Ergebnisliste';
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(AskQuestion)
            {
                Caption = 'Frage senden';
                Image = Start;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    FinanceChat: Codeunit "AI Finance Chat";
                    TempResult: Record "AI Finance Chat Result" temporary;
                begin
                    if DelChr(QuestionText, '<>', ' ') = '' then
                        Error('Bitte gib zuerst eine Frage ein.');
                    Commit();
                    AnswerText := FinanceChat.AnswerQuestion(QuestionText, TempResult);
                    CurrPage.ResultPart.Page.LoadResults(TempResult);
                    CurrPage.Update(false);
                end;
            }
            action(AnalyzeFinanceWithAzure)
            {
                Caption = 'Finanzdaten mit Azure auswerten';
                Image = Start;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    FinanceChat: Codeunit "AI Finance Chat";
                    TempResult: Record "AI Finance Chat Result" temporary;
                begin
                    if DelChr(QuestionText, '<>', ' ') = '' then
                        Error('Bitte beschreibe zuerst die gewünschte Auswertung.');
                    if (MaxRows < 1) or (MaxRows > 20) then
                        Error('Die maximale Zeilenanzahl muss zwischen 1 und 20 liegen.');
                    if not Confirm(StrSubstNo(
                        'Frage, Umsatzkennzahl, offene Posten und Lagerdaten einschließlich Rechnungsnummern, Debitorennummern, Namen, Fälligkeiten, Artikelnr., Beschreibungen, Beständen und Lagerwerten an Azure senden? Es werden höchstens %1 Rechnungen, %1 Debitoren und %1 Artikel übertragen.',
                        MaxRows), false)
                    then
                        exit;

                    Commit();
                    AnswerText := FinanceChat.AnalyzeWithAzure(QuestionText, AnalysisPeriod, MaxRows, TempResult);
                    CurrPage.ResultPart.Page.LoadResults(TempResult);
                    CurrPage.Update(false);
                end;
            }
        }
    }

    var
        QuestionText: Text;
        AnswerText: Text;
        AnalysisPeriod: Enum "AI Finance Period";
        MaxRows: Integer;

    trigger OnOpenPage()
    begin
        if MaxRows = 0 then
            MaxRows := 10;
    end;
}

codeunit 50102 "AI Finance Chat"
{
    procedure AnswerQuestion(Question: Text; var TempResult: Record "AI Finance Chat Result" temporary) Answer: Text
    var
        AIDiscovery: Codeunit "AI API Discovery";
        PlanToken: JsonToken;
        PlanObject: JsonObject;
        PlanText: Text;
        Intent: Text;
        Period: Text;
        TopText: Text;
        TopCount: Integer;
    begin
        PlanText := AIDiscovery.ParseFinanceQuestion(Question);
        if not PlanToken.ReadFrom(PlanText) then
            Error('Die KI-Antwort konnte nicht als Finanzfrage gelesen werden.');
        PlanObject := PlanToken.AsObject();
        Intent := GetJsonText(PlanObject, 'intent');
        Period := GetJsonText(PlanObject, 'period');
        TopText := GetJsonText(PlanObject, 'top');
        if not Evaluate(TopCount, TopText) then
            TopCount := 10;
        if TopCount < 1 then
            TopCount := 10;
        if TopCount > 20 then
            TopCount := 20;
        TempResult.Reset();
        TempResult.DeleteAll();

        case Intent of
            'open_invoices':
                Answer := GetOpenInvoices(TopCount, TempResult);
            'revenue':
                Answer := GetRevenue(Period, TempResult);
            'customer_balances':
                Answer := GetCustomerBalances(TopCount, TempResult);
            'item_stock', 'inventory_value', 'out_of_stock', 'negative_stock':
                Answer := GetInventory(Intent, GetJsonText(PlanObject, 'item'), GetJsonText(PlanObject, 'location'), TopCount, TempResult);
            else
                Answer := 'Ich kann offene Rechnungen, Umsatz, Debitorensalden, Artikelbestand, Lagerwert sowie Artikel ohne oder mit negativem Bestand auswerten. Für Artikel und Lagerorte bitte die genaue Nummer bzw. den Code angeben.';
        end;
    end;

    procedure AnalyzeWithAzure(Question: Text; Period: Enum "AI Finance Period"; MaxRows: Integer; var TempResult: Record "AI Finance Chat Result" temporary) Answer: Text
    var
        AIDiscovery: Codeunit "AI API Discovery";
        AnalysisToken: JsonToken;
        AnalysisObject: JsonObject;
        FindingsToken: JsonToken;
        Findings: JsonArray;
        FindingToken: JsonToken;
        FindingObject: JsonObject;
        Payload: Text;
        AnalysisText: Text;
        Category: Text;
        Finding: Text;
        FindingValue: Text;
        i: Integer;
        EntryNo: Integer;
    begin
        if MaxRows < 1 then
            MaxRows := 1;
        if MaxRows > 20 then
            MaxRows := 20;

        Payload := BuildFinancePayload(Question, Period, MaxRows);
        AnalysisText := AIDiscovery.AnalyzeFinancePayload(Payload);
        if not AnalysisToken.ReadFrom(AnalysisText) then
            Error('Die Azure-Auswertung konnte nicht als JSON gelesen werden.');
        AnalysisObject := AnalysisToken.AsObject();
        Answer := GetJsonText(AnalysisObject, 'summary');
        if Answer = '' then
            Answer := 'Azure hat keine Zusammenfassung zurückgegeben.';

        TempResult.Reset();
        TempResult.DeleteAll();
        if AnalysisObject.Get('findings', FindingsToken) and FindingsToken.IsArray() then begin
            Findings := FindingsToken.AsArray();
            for i := 0 to Findings.Count() - 1 do
                if (EntryNo < 20) and Findings.Get(i, FindingToken) then begin
                    FindingObject := FindingToken.AsObject();
                    Category := GetJsonText(FindingObject, 'category');
                    Finding := GetJsonText(FindingObject, 'finding');
                    FindingValue := GetJsonText(FindingObject, 'value');
                    if Finding <> '' then begin
                        EntryNo += 1;
                        TempResult.Init();
                        TempResult."Entry No." := EntryNo;
                        TempResult.Category := CopyStr(Category, 1, MaxStrLen(TempResult.Category));
                        TempResult."AI Finding" := CopyStr(Finding, 1, MaxStrLen(TempResult."AI Finding"));
                        TempResult."AI Value" := CopyStr(FindingValue, 1, MaxStrLen(TempResult."AI Value"));
                        TempResult.Insert();
                    end;
                end;
        end;
    end;

    local procedure BuildFinancePayload(Question: Text; Period: Enum "AI Finance Period"; MaxRows: Integer) Payload: Text
    var
        LedgerEntry: Record "Cust. Ledger Entry";
        SalesLedgerEntry: Record "Cust. Ledger Entry";
        Customer: Record Customer;
        FinanceData: JsonObject;
        Metrics: JsonObject;
        InvoiceDetails: JsonArray;
        InvoiceData: JsonObject;
        CustomerDetails: JsonArray;
        CustomerData: JsonObject;
        InventoryRows: Record "AI Finance Chat Result" temporary;
        InventoryDetails: JsonArray;
        InventoryData: JsonObject;
        InventorySummary: Text;
        CustomerNos: array[20] of Code[20];
        CustomerNames: array[20] of Text[100];
        CustomerBalances: array[20] of Decimal;
        StartDate: Date;
        EndDate: Date;
        PeriodDescription: Text;
        PeriodKey: Text;
        InvoiceCount: Integer;
        InvoiceDetailCount: Integer;
        PositiveCustomerCount: Integer;
        Position: Integer;
        Shift: Integer;
        i: Integer;
        Inserted: Boolean;
        OpenInvoiceTotal: Decimal;
        PositiveBalanceTotal: Decimal;
    begin
        PeriodKey := GetPeriodKey(Period);
        GetPeriodBounds(PeriodKey, StartDate, EndDate, PeriodDescription);

        if StartDate <> 0D then
            SalesLedgerEntry.SetRange("Posting Date", StartDate, EndDate);
        SalesLedgerEntry.CalcSums("Sales (LCY)");

        LedgerEntry.SetRange(Open, true);
        LedgerEntry.SetRange("Document Type", LedgerEntry."Document Type"::Invoice);
        LedgerEntry.SetFilter("Remaining Amt. (LCY)", '>0');
        LedgerEntry.SetAutoCalcFields("Remaining Amt. (LCY)");
        if LedgerEntry.FindSet() then
            repeat
                InvoiceCount += 1;
                OpenInvoiceTotal += LedgerEntry."Remaining Amt. (LCY)";
                if InvoiceDetailCount < MaxRows then begin
                    InvoiceDetailCount += 1;
                    Clear(InvoiceData);
                    InvoiceData.Add('invoiceNo', LedgerEntry."Document No.");
                    InvoiceData.Add('customerNo', LedgerEntry."Customer No.");
                    InvoiceData.Add('customerName', LedgerEntry."Customer Name");
                    InvoiceData.Add('dueDate', Format(LedgerEntry."Due Date"));
                    InvoiceData.Add('remainingAmountLCY', LedgerEntry."Remaining Amt. (LCY)");
                    InvoiceDetails.Add(InvoiceData);
                end;
            until LedgerEntry.Next() = 0;

        Customer.SetLoadFields("No.", Name);
        if Customer.FindSet() then
            repeat
                Customer.CalcFields("Balance (LCY)");
                if Customer."Balance (LCY)" > 0 then begin
                    PositiveCustomerCount += 1;
                    PositiveBalanceTotal += Customer."Balance (LCY)";
                    Inserted := false;
                    for Position := 1 to MaxRows do
                        if (not Inserted) and (Customer."Balance (LCY)" > CustomerBalances[Position]) then begin
                            for Shift := MaxRows downto Position + 1 do begin
                                CustomerBalances[Shift] := CustomerBalances[Shift - 1];
                                CustomerNos[Shift] := CustomerNos[Shift - 1];
                                CustomerNames[Shift] := CustomerNames[Shift - 1];
                            end;
                            CustomerBalances[Position] := Customer."Balance (LCY)";
                            CustomerNos[Position] := Customer."No.";
                            CustomerNames[Position] := Customer.Name;
                            Inserted := true;
                        end;
                end;
            until Customer.Next() = 0;

        for i := 1 to MaxRows do
            if CustomerNos[i] <> '' then begin
                Clear(CustomerData);
                CustomerData.Add('customerNo', CustomerNos[i]);
                CustomerData.Add('customerName', CustomerNames[i]);
                CustomerData.Add('balanceLCY', CustomerBalances[i]);
                CustomerDetails.Add(CustomerData);
            end;

        Metrics.Add('bookedNetRevenueLCY', SalesLedgerEntry."Sales (LCY)");
        Metrics.Add('openInvoiceCount', InvoiceCount);
        Metrics.Add('openInvoiceTotalLCY', OpenInvoiceTotal);
        Metrics.Add('positiveBalanceCustomerCount', PositiveCustomerCount);
        Metrics.Add('positiveBalanceTotalLCY', PositiveBalanceTotal);
        FinanceData.Add('question', Question);
        FinanceData.Add('revenuePeriod', PeriodDescription);
        FinanceData.Add('revenueStartDate', Format(StartDate));
        FinanceData.Add('revenueEndDate', Format(EndDate));
        FinanceData.Add('maxDetailRows', MaxRows);
        FinanceData.Add('metrics', Metrics);
        FinanceData.Add('openInvoiceDetails', InvoiceDetails);
        FinanceData.Add('topDebtorDetails', CustomerDetails);
        InventorySummary := GetInventory('inventory_value', '', '', MaxRows, InventoryRows);
        if InventoryRows.FindSet() then
            repeat
                Clear(InventoryData);
                InventoryData.Add('itemNo', InventoryRows."Item No.");
                InventoryData.Add('description', InventoryRows.Description);
                InventoryData.Add('quantity', InventoryRows.Quantity);
                InventoryData.Add('baseUnitOfMeasure', InventoryRows."Unit of Measure");
                InventoryData.Add('actualCostLCY', InventoryRows.Amount);
                InventoryData.Add('expectedCostLCY', InventoryRows."Expected Cost");
                InventoryDetails.Add(InventoryData);
            until InventoryRows.Next() = 0;
        FinanceData.Add('inventorySummary', InventorySummary);
        FinanceData.Add('inventoryAsOfWorkDate', Format(WorkDate()));
        FinanceData.Add('inventoryDetails', InventoryDetails);
        FinanceData.WriteTo(Payload);
    end;

    local procedure GetPeriodKey(Period: Enum "AI Finance Period") PeriodKey: Text
    begin
        case Period of
            Period::ThisMonth:
                PeriodKey := 'this_month';
            Period::LastMonth:
                PeriodKey := 'last_month';
            Period::ThisYear:
                PeriodKey := 'this_year';
            Period::LastYear:
                PeriodKey := 'last_year';
            Period::AllTime:
                PeriodKey := 'all_time';
        end;
    end;

    local procedure GetOpenInvoices(TopCount: Integer; var TempResult: Record "AI Finance Chat Result" temporary) Answer: Text
    var
        LedgerEntry: Record "Cust. Ledger Entry";
        Customer: Record Customer;
        InvoiceCount: Integer;
        DisplayedCount: Integer;
        TotalRemaining: Decimal;
        CustomerName: Text;
    begin
        LedgerEntry.SetRange(Open, true);
        LedgerEntry.SetRange("Document Type", LedgerEntry."Document Type"::Invoice);
        LedgerEntry.SetFilter("Remaining Amt. (LCY)", '>0');
        LedgerEntry.SetAutoCalcFields("Remaining Amt. (LCY)");
        Answer := 'Offene Rechnungen (positive Restbeträge, Mandantenwährung):';

        if LedgerEntry.FindSet() then
            repeat
                InvoiceCount += 1;
                TotalRemaining += LedgerEntry."Remaining Amt. (LCY)";
                if DisplayedCount < TopCount then begin
                    DisplayedCount += 1;
                    if Customer.Get(LedgerEntry."Customer No.") then
                        CustomerName := Customer.Name
                    else
                        CustomerName := LedgerEntry."Customer No.";
                    TempResult.Init();
                    TempResult."Entry No." := DisplayedCount;
                    TempResult.Category := 'Offene Rechnung';
                    TempResult."Reference No." := LedgerEntry."Document No.";
                    TempResult."Customer No." := LedgerEntry."Customer No.";
                    TempResult."Customer Name" := CopyStr(CustomerName, 1, MaxStrLen(TempResult."Customer Name"));
                    TempResult."Due Date" := LedgerEntry."Due Date";
                    TempResult.Amount := LedgerEntry."Remaining Amt. (LCY)";
                    TempResult.Insert();
                end;
            until LedgerEntry.Next() = 0;

        if InvoiceCount = 0 then
            exit('Es wurden keine offenen Rechnungen mit positivem Restbetrag gefunden.');

        Answer := Format(InvoiceCount) + ' offene Rechnung(en); Summe: ' +
            Format(TotalRemaining) + ' in Mandantenwährung.';
        if InvoiceCount > DisplayedCount then
            Answer += ' Angezeigt werden die ersten ' + Format(DisplayedCount) + ' Einträge.';
    end;

    local procedure GetRevenue(Period: Text; var TempResult: Record "AI Finance Chat Result" temporary) Answer: Text
    var
        LedgerEntry: Record "Cust. Ledger Entry";
        StartDate: Date;
        EndDate: Date;
        PeriodDescription: Text;
    begin
        GetPeriodBounds(Period, StartDate, EndDate, PeriodDescription);
        if StartDate <> 0D then
            LedgerEntry.SetRange("Posting Date", StartDate, EndDate);
        LedgerEntry.CalcSums("Sales (LCY)");
        Answer := 'Gebuchter Netto-Umsatz ' + PeriodDescription + ': ' + Format(LedgerEntry."Sales (LCY)") +
            ' in Mandantenwährung.';
        TempResult.Init();
        TempResult."Entry No." := 1;
        TempResult.Category := 'Netto-Umsatz';
        TempResult.Description := CopyStr(PeriodDescription, 1, MaxStrLen(TempResult.Description));
        TempResult.Amount := LedgerEntry."Sales (LCY)";
        TempResult.Insert();
    end;

    local procedure GetCustomerBalances(TopCount: Integer; var TempResult: Record "AI Finance Chat Result" temporary) Answer: Text
    var
        Customer: Record Customer;
        CustomerNos: array[20] of Code[20];
        CustomerNames: array[20] of Text[100];
        Balances: array[20] of Decimal;
        Inserted: Boolean;
        Position: Integer;
        Shift: Integer;
        i: Integer;
    begin
        Customer.SetLoadFields("No.", Name);
        if Customer.FindSet() then
            repeat
                Customer.CalcFields("Balance (LCY)");
                Inserted := false;
                if Customer."Balance (LCY)" > 0 then
                    for Position := 1 to TopCount do
                        if (not Inserted) and (Customer."Balance (LCY)" > Balances[Position]) then begin
                            for Shift := TopCount downto Position + 1 do begin
                                Balances[Shift] := Balances[Shift - 1];
                                CustomerNos[Shift] := CustomerNos[Shift - 1];
                                CustomerNames[Shift] := CustomerNames[Shift - 1];
                            end;
                            Balances[Position] := Customer."Balance (LCY)";
                            CustomerNos[Position] := Customer."No.";
                            CustomerNames[Position] := Customer.Name;
                            Inserted := true;
                        end;
            until Customer.Next() = 0;

        Answer := 'Debitorensalden, absteigend sortiert (Mandantenwährung).';
        for i := 1 to TopCount do
            if CustomerNos[i] <> '' then begin
                TempResult.Init();
                TempResult."Entry No." := i;
                TempResult.Category := 'Debitorensaldo';
                TempResult."Customer No." := CustomerNos[i];
                TempResult."Customer Name" := CustomerNames[i];
                TempResult.Amount := Balances[i];
                TempResult.Insert();
            end;
        if CustomerNos[1] = '' then
            Answer := 'Es wurden keine Debitoren mit positivem Saldo gefunden.';
    end;

    local procedure GetInventory(Intent: Text; ItemSearch: Text; LocationCode: Text; TopCount: Integer; var TempResult: Record "AI Finance Chat Result" temporary) Answer: Text
    var
        Item: Record Item;
        Location: Record Location;
        ValueEntry: Record "Value Entry";
        MatchCount: Integer;
        DisplayedCount: Integer;
        ActualCost: Decimal;
        ExpectedCost: Decimal;
        TotalActualCost: Decimal;
        TotalExpectedCost: Decimal;
        Matches: Boolean;
    begin
        // AI parameters are literal values, never executable BC filter expressions.
        if StrLen(LocationCode) > MaxStrLen(Location.Code) then
            exit('Der Lagerortcode ist zu lang. Bitte den genauen Code angeben.');
        if LocationCode <> '' then
            if not Location.Get(LocationCode) then
                exit('Lagerort ' + LocationCode + ' wurde nicht gefunden. Bitte den genauen Code angeben.');

        Item.SetRange(Type, Item.Type::Inventory);
        // An exact item number takes precedence over description matches.
        if (ItemSearch <> '') and (StrLen(ItemSearch) <= MaxStrLen(Item."No.")) then
            if Item.Get(ItemSearch) then
                Item.SetRange("No.", Item."No.");
        Item.SetRange("Date Filter", 0D, WorkDate());
        if LocationCode <> '' then
            Item.SetRange("Location Filter", Location.Code);
        Item.SetAutoCalcFields(Inventory);
        if Item.FindSet() then
            repeat
                Matches := (ItemSearch = '') or (UpperCase(Item."No.") = UpperCase(ItemSearch)) or
                    (StrPos(UpperCase(Item.Description), UpperCase(ItemSearch)) > 0);
                if Intent = 'out_of_stock' then
                    Matches := Matches and (Item.Inventory = 0);
                if Intent = 'negative_stock' then
                    Matches := Matches and (Item.Inventory < 0);
                if Matches then begin
                    MatchCount += 1;
                    // Net posted actual and expected costs, including outbound entries and adjustments.
                    ValueEntry.Reset();
                    ValueEntry.SetRange("Item No.", Item."No.");
                    ValueEntry.SetRange("Posting Date", 0D, WorkDate());
                    if LocationCode <> '' then
                        ValueEntry.SetRange("Location Code", Location.Code);
                    ValueEntry.CalcSums("Cost Amount (Actual)", "Cost Amount (Expected)");
                    ActualCost := ValueEntry."Cost Amount (Actual)";
                    ExpectedCost := ValueEntry."Cost Amount (Expected)";
                    TotalActualCost += ActualCost;
                    TotalExpectedCost += ExpectedCost;
                    if DisplayedCount < TopCount then begin
                        DisplayedCount += 1;
                        TempResult.Init();
                        TempResult."Entry No." := DisplayedCount;
                        if Intent = 'inventory_value' then
                            TempResult.Category := 'Lagerwert (MW)'
                        else
                            TempResult.Category := 'Artikelbestand';
                        TempResult."Item No." := Item."No.";
                        TempResult.Description := Item.Description;
                        TempResult.Quantity := Item.Inventory;
                        TempResult."Unit of Measure" := Item."Base Unit of Measure";
                        TempResult.Amount := ActualCost;
                        TempResult."Expected Cost" := ExpectedCost;
                        TempResult."Location Code" := Location.Code;
                        TempResult.Insert();
                    end;
                end;
            until Item.Next() = 0;

        if MatchCount = 0 then
            exit('Keine passenden Lagerartikel gefunden. Bitte Artikelnr., Beschreibung und Lagerort prüfen.');
        Answer := StrSubstNo('%1 Lagerartikel zum Arbeitsdatum %2. Angezeigt: %3. Tatsächlicher Lagerwert: %4; erwarteter Lagerwert: %5; zusammen: %6 (Mandantenwährung).',
            MatchCount, WorkDate(), DisplayedCount, TotalActualCost, TotalExpectedCost, TotalActualCost + TotalExpectedCost);
        if LocationCode <> '' then
            Answer += ' Lagerort: ' + Location.Code + '.'
        else
            Answer += ' Alle Lagerorte.';
        Answer += ' Bestand in der jeweiligen Basiseinheit; Betrag je Zeile = tatsächlicher Lagerwert. Werte nach Buchungsdatum, abhängig von der gebuchten Kostenregulierung; keine Reservierungs-/Verfügbarkeitsberechnung.';
    end;

    local procedure GetPeriodBounds(Period: Text; var StartDate: Date; var EndDate: Date; var PeriodDescription: Text)
    var
        Today: Date;
        Month: Integer;
        Year: Integer;
    begin
        Today := WorkDate();
        Year := Date2DMY(Today, 3);
        Month := Date2DMY(Today, 2);
        case Period of
            'last_month':
                begin
                    Month -= 1;
                    if Month = 0 then begin
                        Month := 12;
                        Year -= 1;
                    end;
                    StartDate := DMY2Date(1, Month, Year);
                    EndDate := CalcDate('<1M>', StartDate) - 1;
                    PeriodDescription := 'im letzten Monat';
                end;
            'this_year':
                begin
                    StartDate := DMY2Date(1, 1, Year);
                    EndDate := Today;
                    PeriodDescription := 'seit Jahresbeginn';
                end;
            'last_year':
                begin
                    StartDate := DMY2Date(1, 1, Year - 1);
                    EndDate := DMY2Date(31, 12, Year - 1);
                    PeriodDescription := 'im letzten Jahr';
                end;
            'all_time':
                begin
                    Clear(StartDate);
                    Clear(EndDate);
                    PeriodDescription := 'über die gesamte Buchungshistorie';
                end;
            else begin
                StartDate := DMY2Date(1, Month, Year);
                EndDate := Today;
                PeriodDescription := 'im aktuellen Monat';
            end;
        end;
    end;

    local procedure GetJsonText(Obj: JsonObject; Name: Text) Value: Text
    var
        Token: JsonToken;
    begin
        if Obj.Get(Name, Token) then
            if Token.IsValue() and not Token.AsValue().IsNull() then
                Value := Token.AsValue().AsText();
    end;
}
