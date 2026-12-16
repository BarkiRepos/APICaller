table 50110 "OCR Setup"
{
    Caption = 'OCR Einrichtung';
    DataClassification = CustomerContent;

    fields
    {
        field(1; Code; Code[10]) { }
        field(2; Endpoint; Text[250]) { }
        field(3; "Analyzer ID"; Text[64]) { InitValue = 'prebuilt-read'; }
        field(4; "API Version"; Text[30]) { InitValue = '2026-06-01-preview'; }
        field(5; "Secret Key"; Guid) { Editable = false; }
    }

    keys
    {
        key(PK; Code) { Clustered = true; }
    }

    trigger OnDelete()
    begin
        if not IsNullGuid("Secret Key") then
            if IsolatedStorage.Contains(Format("Secret Key"), DataScope::Company) then
                IsolatedStorage.Delete(Format("Secret Key"), DataScope::Company);
    end;

    procedure SetSecret(NewSecret: Text)
    begin
        if IsNullGuid("Secret Key") then
            "Secret Key" := CreateGuid();
        if EncryptionEnabled() then
            IsolatedStorage.SetEncrypted(Format("Secret Key"), NewSecret, DataScope::Company)
        else
            IsolatedStorage.Set(Format("Secret Key"), NewSecret, DataScope::Company);
    end;

    procedure GetSecret() Value: Text
    begin
        if IsNullGuid("Secret Key") then
            exit('');
        if not IsolatedStorage.Get(Format("Secret Key"), DataScope::Company, Value) then
            Value := '';
    end;
}

page 50110 "OCR Setup"
{
    Caption = 'OCR Einrichtung';
    PageType = Card;
    SourceTable = "OCR Setup";
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(Azure)
            {
                Caption = 'Azure Content Understanding';
                field(Endpoint; Rec.Endpoint)
                {
                    ToolTip = 'Ressourcen-URL ohne Pfad, z.B. https://<resource>.services.ai.azure.com';
                }
                field("Analyzer ID"; Rec."Analyzer ID")
                {
                    ToolTip = 'prebuilt-read liest nur Text (OCR). prebuilt-layout liefert zusaetzlich Tabellen und Struktur.';
                }
                field("API Version"; Rec."API Version") { }
                field(SecretText; SecretText)
                {
                    Caption = 'API-Schluessel';
                    ExtendedDatatype = Masked;
                    trigger OnValidate()
                    begin
                        Rec.SetSecret(SecretText);
                    end;
                }
            }
        }
    }

    var
        SecretText: Text;

    trigger OnOpenPage()
    begin
        if not Rec.Get('DEFAULT') then begin
            Rec.Init();
            Rec.Code := 'DEFAULT';
            Rec.Insert(true);
        end;
    end;

    trigger OnAfterGetRecord()
    begin
        if IsNullGuid(Rec."Secret Key") then
            SecretText := ''
        else
            SecretText := '********';
    end;
}

codeunit 50103 "OCR Reader"
{
    // Liest ein Dokument ueber Azure Content Understanding (OCR) und speichert das Ergebnis
    // ueber die Feld-Zuordnung der API-Konfiguration (API Result Header / Lines).
    // Vor dem Aufruf muss ein Commit() erfolgt sein (HttpClient in Schreibtransaktion nicht erlaubt).

    procedure AnalyzeFile(ConfigCode: Code[20]; var FileStream: InStream): Integer
    var
        Setup: Record "OCR Setup";
        Request: HttpRequestMessage;
        Content: HttpContent;
        ContentHeaders: HttpHeaders;
        ReqHeaders: HttpHeaders;
    begin
        LoadSetup(Setup);

        Request.Method := 'POST';
        Request.SetRequestUri(StrSubstNo('%1/contentunderstanding/analyzers/%2:analyzeBinary?api-version=%3',
            DelChr(Setup.Endpoint, '>', '/'), Setup."Analyzer ID", Setup."API Version"));
        Request.GetHeaders(ReqHeaders);
        ReqHeaders.Add('Ocp-Apim-Subscription-Key', Setup.GetSecret());

        Content.WriteFrom(FileStream);
        Content.GetHeaders(ContentHeaders);
        ContentHeaders.Remove('Content-Type');
        ContentHeaders.Add('Content-Type', 'application/octet-stream');
        Request.Content := Content;

        exit(SendAndStore(ConfigCode, Setup, Request));
    end;

    local procedure SendAndStore(ConfigCode: Code[20]; Setup: Record "OCR Setup"; var Request: HttpRequestMessage): Integer
    var
        Config: Record "API Config Header";
        ResultHdr: Record "API Result Header";
        Client: HttpClient;
        Response: HttpResponseMessage;
        Locations: List of [Text];
        ResponseText: Text;
        ErrorText: Text;
    begin
        Config.Get(ConfigCode);
        ResultHdr.Init();
        ResultHdr."Config Code" := Config.Code;
        ResultHdr."Executed At" := CurrentDateTime();
        Client.Timeout(120000);

        if not Client.Send(Request, Response) then
            exit(Fail(ResultHdr, 0, GetLastErrorText(), ''));

        Response.Content.ReadAs(ResponseText);
        if not Response.IsSuccessStatusCode() then
            exit(Fail(ResultHdr, Response.HttpStatusCode(), BuildError(Response.ReasonPhrase(), ResponseText), ResponseText));

        if not Response.Headers.GetValues('Operation-Location', Locations) then
            exit(Fail(ResultHdr, Response.HttpStatusCode(), 'Antwort enthaelt keine Operation-Location', ResponseText));

        if not WaitForResult(Setup, Locations.Get(1), ResponseText, ErrorText) then
            exit(Fail(ResultHdr, 0, ErrorText, ResponseText));

        ResultHdr."HTTP Status" := 200;
        ResultHdr.Success := true;
        ResultHdr.SetResponseBody(ResponseText);
        ResultHdr.Insert(true);

        StoreResult(Config, ResultHdr, ResponseText);
        ResultHdr.Modify();
        exit(ResultHdr."Entry No.");
    end;

    local procedure WaitForResult(Setup: Record "OCR Setup"; OperationUrl: Text; var ResultText: Text; var ErrorText: Text): Boolean
    var
        Status: Text;
        i: Integer;
    begin
        for i := 1 to 40 do begin
            Sleep(2000);
            if not PollOnce(Setup, OperationUrl, ResultText, Status, ErrorText) then
                exit(false);
            case Status of
                'succeeded':
                    exit(true);
                'failed', 'canceled':
                    begin
                        ErrorText := BuildError('Analyse ' + Status, ResultText);
                        exit(false);
                    end;
            end;
        end;
        ErrorText := 'Zeitueberschreitung: Analyse nicht rechtzeitig abgeschlossen';
        exit(false);
    end;

    local procedure PollOnce(Setup: Record "OCR Setup"; OperationUrl: Text; var ResultText: Text; var Status: Text; var ErrorText: Text): Boolean
    var
        Client: HttpClient;
        Request: HttpRequestMessage;
        Response: HttpResponseMessage;
        ReqHeaders: HttpHeaders;
        Root: JsonToken;
        StatusToken: JsonToken;
    begin
        Client.Timeout(60000);
        Request.Method := 'GET';
        Request.SetRequestUri(OperationUrl);
        Request.GetHeaders(ReqHeaders);
        ReqHeaders.Add('Ocp-Apim-Subscription-Key', Setup.GetSecret());

        if not Client.Send(Request, Response) then begin
            ErrorText := GetLastErrorText();
            exit(false);
        end;
        Response.Content.ReadAs(ResultText);
        if not Response.IsSuccessStatusCode() then begin
            ErrorText := BuildError(Response.ReasonPhrase(), ResultText);
            exit(false);
        end;

        Status := '';
        if Root.ReadFrom(ResultText) then
            if Root.SelectToken('status', StatusToken) then
                if StatusToken.IsValue() then
                    Status := LowerCase(StatusToken.AsValue().AsText());
        exit(true);
    end;

    local procedure StoreResult(Config: Record "API Config Header"; var ResultHdr: Record "API Result Header"; ResponseText: Text)
    var
        APICaller: Codeunit "API Caller";
        Root: JsonToken;
        Contents: JsonToken;
        Item: JsonToken;
        TextToken: JsonToken;
        Arr: JsonArray;
        i: Integer;
    begin
        // Config ist hier nur eine Kopie: der Standard-Root-Path wird nicht gespeichert
        if Config."Result Root Path" = '' then
            Config."Result Root Path" := 'result.contents';

        // Felder laut Feld-Zuordnung speichern (ohne Zuordnung werden die Felder automatisch erkannt)
        APICaller.StoreResponse(Config, ResultHdr, ResponseText);

        // Voller Text in Bloecken, weil "Value" auf 2048 Zeichen begrenzt ist
        if not Root.ReadFrom(ResponseText) then
            exit;
        if not Root.SelectToken('result.contents', Contents) then
            exit;
        if not Contents.IsArray() then
            exit;
        Arr := Contents.AsArray();
        for i := 0 to Arr.Count() - 1 do begin
            Arr.Get(i, Item);
            if Item.SelectToken('markdown', TextToken) then
                if TextToken.IsValue() then
                    AddText(ResultHdr."Entry No.", i + 1, TextToken.AsValue().AsText());
        end;
    end;

    local procedure AddText(EntryNo: Integer; RowNo: Integer; FullText: Text)
    var
        ResultLine: Record "API Result Line";
        ChunkSize: Integer;
        Pos: Integer;
        Part: Integer;
    begin
        ChunkSize := MaxStrLen(ResultLine.Value);
        Pos := 1;
        while Pos <= StrLen(FullText) do begin
            Part += 1;
            ResultLine.Init();
            ResultLine."Entry No." := EntryNo;
            ResultLine."Row No." := RowNo;
            ResultLine."Column No." := 1000 + Part;
            ResultLine."Column Name" := 'OCR-Text ' + Format(Part);
            ResultLine.Value := CopyStr(FullText, Pos, ChunkSize);
            ResultLine.Insert();
            Pos += ChunkSize;
        end;
    end;

    local procedure Fail(var ResultHdr: Record "API Result Header"; HttpStatus: Integer; ErrorText: Text; Body: Text): Integer
    begin
        ResultHdr."HTTP Status" := HttpStatus;
        ResultHdr.Success := false;
        ResultHdr."Error Message" := CopyStr(ErrorText, 1, MaxStrLen(ResultHdr."Error Message"));
        if Body <> '' then
            ResultHdr.SetResponseBody(Body);
        ResultHdr.Insert(true);
        exit(ResultHdr."Entry No.");
    end;

    local procedure BuildError(Reason: Text; ResponseText: Text): Text
    var
        Root: JsonToken;
        Msg: JsonToken;
    begin
        if Root.ReadFrom(ResponseText) then
            if Root.SelectToken('error.message', Msg) then
                if Msg.IsValue() then
                    exit(Reason + ': ' + Msg.AsValue().AsText());
        exit(Reason + ': ' + ResponseText);
    end;

    local procedure LoadSetup(var Setup: Record "OCR Setup")
    begin
        if not Setup.Get('DEFAULT') then
            Error('Bitte zuerst die OCR-Einrichtung ausfuellen.');
        Setup.TestField(Endpoint);
        Setup.TestField("Analyzer ID");
        Setup.TestField("API Version");
        if Setup.GetSecret() = '' then
            Error('Bitte zuerst den API-Schluessel in der OCR-Einrichtung hinterlegen.');
    end;
}
