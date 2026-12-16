page 50100 "API Config List"
{
    Caption = 'API Konfigurationen';
    PageType = List;
    SourceTable = "API Config Header";
    CardPageId = "API Config Card";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field(Code; Rec.Code) { }
                field(Description; Rec.Description) { }
                field("Base URL"; Rec."Base URL") { }
                field(Endpoint; Rec.Endpoint) { }
                field("Http Method"; Rec."Http Method") { }
                field(Enabled; Rec.Enabled) { }
            }
        }
    }

    actions
    {
        area(Navigation)
        {
            action(SpendcubeExtraction)
            {
                Caption = 'Spendcube PO Invoice Extraction';
                Image = ExportToExcel;
                RunObject = page "Spendcube Setup";
            }
            action(Results)
            {
                Caption = 'Ergebnisse';
                Image = List;
                RunObject = page "API Result List";
                RunPageLink = "Config Code" = field(Code);
            }
        }
        area(Processing)
        {
            action(CopyConfig)
            {
                Caption = 'Konfiguration kopieren';
                Image = Copy;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    ConfigMgt: Codeunit "API Config Mgt";
                begin
                    ConfigMgt.CopyWithDialog(Rec);
                end;
            }
        }
    }
}

page 50101 "API Config Card"
{
    Caption = 'API Konfiguration';
    PageType = Card;
    SourceTable = "API Config Header";
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'Allgemein';
                field(Code; Rec.Code) { }
                field(Description; Rec.Description) { }
                field("Base URL"; Rec."Base URL") { }
                field(Endpoint; Rec.Endpoint) { }
                field("Http Method"; Rec."Http Method") { }
                field("Result Root Path"; Rec."Result Root Path")
                {
                    ToolTip = 'JSON-Pfad zum Array/Objekt mit den Daten, z.B. value oder data.items. Leer = Wurzel.';
                }
                field("Content Type"; Rec."Content Type") { }
                field(Enabled; Rec.Enabled) { }
            }
            group(Authentication)
            {
                Caption = 'Authentifizierung';
                field("Auth Type"; Rec."Auth Type") { }
                field(Username; Rec.Username) { }
                field(SecretText; SecretText)
                {
                    Caption = 'Passwort / Token / API-Key';
                    ExtendedDatatype = Masked;
                    trigger OnValidate()
                    begin
                        Rec.SetSecret(SecretText);
                    end;
                }
                field("API Key Header"; Rec."API Key Header") { }
            }
            group(Request)
            {
                Caption = 'Request-Body';
                field(BodyText; BodyText)
                {
                    Caption = 'Body';
                    ShowCaption = false;
                    MultiLine = true;
                    ToolTip = 'Request-Body, z.B. JSON. Mehrere Zeilen sind moeglich.';
                    trigger OnValidate()
                    begin
                        Rec.SetRequestBody(BodyText);
                    end;
                }
            }
            group(AIDiscovery)
            {
                Caption = 'KI API-Suche';
                field("AI Search Prompt"; Rec."AI Search Prompt")
                {
                    Caption = 'Gesuchte Information';
                    MultiLine = true;
                    ToolTip = 'Beschreibe die benötigten Informationen. Die KI sucht passende öffentliche APIs.';
                }
            }
            part(ParamPart; "API Config Params")
            {
                Caption = 'Parameter (Query / Header)';
                SubPageLink = "Config Code" = field(Code);
            }
            part(FieldPart; "API Config Fields")
            {
                Caption = 'Feld-Zuordnung (leer = alle Felder speichern)';
                SubPageLink = "Config Code" = field(Code);
            }
        }
    }

    actions
    {
        area(Navigation)
        {
            action(Results)
            {
                Caption = 'API Ergebnisse';
                Image = List;
                RunObject = page "API Result List";
                RunPageLink = "Config Code" = field(Code);
            }
        }
        area(Processing)
        {
            action(AIDiscoverySetup)
            {
                Caption = 'KI-Suche einrichten';
                Image = Setup;
                RunObject = page "AI Discovery Setup";
            }
            action(AIFinanceChat)
            {
                Caption = 'Finanz-Chat öffnen';
                Image = View;
                RunObject = page "AI Finance Chat";
            }
            action(FindPublicAPI)
            {
                Caption = 'Öffentliche API suchen';
                Image = Start;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    AIDiscovery: Codeunit "AI API Discovery";
                begin
                    CurrPage.SaveRecord();
                    Commit();
                    AIDiscovery.SearchAndApply(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(CopyConfig)
            {
                Caption = 'Konfiguration kopieren';
                Image = Copy;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    ConfigMgt: Codeunit "API Config Mgt";
                begin
                    CurrPage.SaveRecord();
                    Commit();
                    ConfigMgt.CopyWithDialog(Rec);
                end;
            }
            action(BuildFieldMapping)
            {
                Caption = 'Felder aus Antwort zerlegen';
                Image = Setup;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Zerlegt die zuletzt erfolgreich abgerufene Antwort vollstaendig in einzelne Pfade und legt sie in der Feld-Zuordnung an.';

                trigger OnAction()
                var
                    ConfigMgt: Codeunit "API Config Mgt";
                    CfgField: Record "API Config Field";
                    ResultLine: Record "API Result Line";
                    Created: Integer;
                    EntryNo: Integer;
                    Capped: Boolean;
                begin
                    CurrPage.SaveRecord();
                    Commit();
                    CfgField.SetRange("Config Code", Rec.Code);
                    if not CfgField.IsEmpty() then
                        if not Confirm('Die vorhandene Feld-Zuordnung (%1 Zeilen) wird ersetzt. Fortfahren?', false, CfgField.Count()) then
                            exit;
                    Created := ConfigMgt.CreateFieldMappingFromLastResult(Rec.Code, Capped, EntryNo);
                    Commit();
                    CurrPage.Update(false);
                    if Capped then
                        Message('%1 Felder angelegt (die Antwort enthaelt mehr, es wurden nur die ersten angelegt). Ergebnis %2 wurde neu aufgebaut.', Created, EntryNo)
                    else
                        Message('%1 Felder angelegt. Ergebnis %2 wurde neu aufgebaut.', Created, EntryNo);
                    ResultLine.SetRange("Entry No.", EntryNo);
                    Page.Run(Page::"API Result Lines", ResultLine);
                end;
            }
            action(OCRSetup)
            {
                Caption = 'OCR einrichten';
                Image = Setup;
                RunObject = page "OCR Setup";
            }
            action(OCRReadFile)
            {
                Caption = 'Dokument per OCR lesen';
                Image = Import;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    OCRReader: Codeunit "OCR Reader";
                    ResultHdr: Record "API Result Header";
                    ResultLine: Record "API Result Line";
                    InStr: InStream;
                    FileName: Text;
                    EntryNo: Integer;
                begin
                    CurrPage.SaveRecord();
                    Commit();
                    if not UploadIntoStream('Dokument fuer OCR waehlen', '',
                        'Dokumente (*.pdf;*.png;*.jpg;*.jpeg;*.tif;*.tiff)|*.pdf;*.png;*.jpg;*.jpeg;*.tif;*.tiff|Alle Dateien (*.*)|*.*',
                        FileName, InStr) then
                        exit;
                    EntryNo := OCRReader.AnalyzeFile(Rec.Code, InStr);
                    Commit(); // Ergebnis auch bei Fehlern behalten
                    ResultHdr.Get(EntryNo);
                    if not ResultHdr.Success then
                        Error('OCR fehlgeschlagen (HTTP %1): %2', ResultHdr."HTTP Status", ResultHdr."Error Message");
                    Message('%1 gelesen: %2 Inhalt(e) gespeichert (Ergebnis %3).', FileName, ResultHdr."Row Count", EntryNo);
                    ResultLine.SetRange("Entry No.", EntryNo);
                    Page.Run(Page::"API Result Lines", ResultLine);
                end;
            }
            action(Execute)
            {
                Caption = 'Ausfuehren';
                Image = Start;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;

                trigger OnAction()
                var
                    APICaller: Codeunit "API Caller";
                    ResultHdr: Record "API Result Header";
                    ResultLine: Record "API Result Line";
                    EntryNo: Integer;
                begin
                    CurrPage.SaveRecord();
                    Commit(); // HttpClient darf nicht in einer Schreibtransaktion laufen
                    EntryNo := APICaller.Execute(Rec.Code);
                    Commit(); // Ergebnis auch bei Fehlern behalten (sonst rollt Error() es zurueck)
                    ResultHdr.Get(EntryNo);
                    if not ResultHdr.Success then
                        Error('Fehlgeschlagen (HTTP %1): %2', ResultHdr."HTTP Status", ResultHdr."Error Message");
                    Message('HTTP %1 - %2 Zeile(n) gespeichert (Ergebnis %3).', ResultHdr."HTTP Status", ResultHdr."Row Count", EntryNo);
                    ResultLine.SetRange("Entry No.", EntryNo);
                    Page.Run(Page::"API Result Lines", ResultLine);
                end;
            }
        }
    }

    var
        SecretText: Text;
        BodyText: Text;

    trigger OnAfterGetRecord()
    begin
        BodyText := Rec.GetRequestBody();
        if IsNullGuid(Rec."Secret Key") then
            SecretText := ''
        else
            SecretText := '********';
    end;
}


page 50102 "API Config Params"
{
    PageType = ListPart;
    SourceTable = "API Config Param";
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field(Type; Rec.Type) { }
                field(Name; Rec.Name) { }
                field(Value; Rec.Value) { }
            }
        }
    }
}

page 50103 "API Config Fields"
{
    PageType = ListPart;
    SourceTable = "API Config Field";
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("JSON Path"; Rec."JSON Path")
                {
                    ToolTip = 'Pfad relativ zum einzelnen Datensatz, z.B. id oder address.city';
                }
                field("Column Name"; Rec."Column Name") { }
                field(Enabled; Rec.Enabled) { }
            }
        }
    }
}

page 50104 "API Result List"
{
    Caption = 'API Ergebnisse';
    PageType = List;
    SourceTable = "API Result Header";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;
    SourceTableView = order(descending);

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("Entry No."; Rec."Entry No.") { }
                field("Config Code"; Rec."Config Code") { }
                field("Executed At"; Rec."Executed At") { }
                field("HTTP Status"; Rec."HTTP Status") { }
                field(Success; Rec.Success) { }
                field("Row Count"; Rec."Row Count") { }
                field("Error Message"; Rec."Error Message") { }
            }
        }
    }

    actions
    {
        area(Navigation)
        {
            action(Lines)
            {
                Caption = 'Zeilen';
                Image = List;
                RunObject = page "API Result Lines";
                RunPageLink = "Entry No." = field("Entry No.");
            }
        }
        area(Processing)
        {
            action(DownloadResponse)
            {
                Caption = 'Rohantwort herunterladen';
                Image = Download;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;

                trigger OnAction()
                begin
                    Rec.DownloadResponse();
                end;
            }
        }
    }
}

page 50105 "API Result Lines"
{
    Caption = 'API Ergebniszeilen';
    PageType = List;
    SourceTable = "API Result Line";
    ApplicationArea = All;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("Entry No."; Rec."Entry No.") { }
                field("Row No."; Rec."Row No.") { }
                field("Column Name"; Rec."Column Name") { }
                field(Value; Rec.Value)
                {
                    ToolTip = 'Anklicken, um den gesamten Wert anzuzeigen.';

                    trigger OnDrillDown()
                    begin
                        ShowFullValue();
                    end;
                }
            }
        }
        area(FactBoxes)
        {
            part(ValuePreview; "API Result Line Preview")
            {
                Caption = 'Vorschau';
                SubPageLink = "Entry No." = field("Entry No."), "Row No." = field("Row No."), "Column No." = field("Column No.");
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ShowValue)
            {
                Caption = 'Gesamten Wert anzeigen';
                Image = View;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;

                trigger OnAction()
                begin
                    ShowFullValue();
                end;
            }
            action(DownloadValue)
            {
                Caption = 'Wert herunterladen';
                Image = Download;

                trigger OnAction()
                begin
                    Rec.DownloadValue();
                end;
            }
        }
    }

    local procedure ShowFullValue()
    var
        Line: Record "API Result Line";
    begin
        Line.Get(Rec."Entry No.", Rec."Row No.", Rec."Column No.");
        Page.RunModal(Page::"API Result Value", Line);
    end;
}
