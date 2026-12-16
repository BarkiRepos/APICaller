codeunit 50100 "API Caller"
{
    // Fuehrt die Konfiguration aus und gibt die Entry No. des Ergebnisses zurueck.
    // Wichtig: vor dem Aufruf darf keine offene Schreibtransaktion existieren (Commit()).
    procedure Execute(ConfigCode: Code[20]): Integer
    var
        Config: Record "API Config Header";
        ResultHdr: Record "API Result Header";
        Client: HttpClient;
        Request: HttpRequestMessage;
        Response: HttpResponseMessage;
        ResponseText: Text;
    begin
        Config.Get(ConfigCode);
        Config.TestField(Enabled);
        Config.TestField("Base URL");

        BuildRequest(Config, Request);
        Client.Timeout(60000);

        ResultHdr.Init();
        ResultHdr."Config Code" := Config.Code;
        ResultHdr."Executed At" := CurrentDateTime();

        if not Client.Send(Request, Response) then begin
            ResultHdr."Error Message" := CopyStr(GetLastErrorText(), 1, MaxStrLen(ResultHdr."Error Message"));
            ResultHdr.Insert(true);
            exit(ResultHdr."Entry No.");
        end;

        Response.Content.ReadAs(ResponseText);
        ResultHdr."HTTP Status" := Response.HttpStatusCode();
        ResultHdr.Success := Response.IsSuccessStatusCode();
        if not ResultHdr.Success then
            ResultHdr."Error Message" := CopyStr(BuildErrorText(Response.ReasonPhrase(), ResponseText), 1, MaxStrLen(ResultHdr."Error Message"));
        ResultHdr.SetResponseBody(ResponseText);
        ResultHdr.Insert(true);

        if ResultHdr.Success then begin
            ParseResponse(Config, ResultHdr, ResponseText);
            ResultHdr.Modify();
        end;
        exit(ResultHdr."Entry No.");
    end;

    local procedure BuildErrorText(Reason: Text; ResponseText: Text): Text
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

    local procedure BuildRequest(Config: Record "API Config Header"; var Request: HttpRequestMessage)
    var
        Param: Record "API Config Param";
        Uri: Codeunit Uri;
        Base64: Codeunit "Base64 Convert";
        Content: HttpContent;
        ReqHeaders: HttpHeaders;
        ContentHeaders: HttpHeaders;
        Url: Text;
        Sep: Text;
        Body: Text;
        Secret: Text;
    begin
        Url := DelChr(Config."Base URL", '>', '/');
        if Config.Endpoint <> '' then
            Url += '/' + DelChr(Config.Endpoint, '<', '/');

        // Query-Parameter
        Param.SetRange("Config Code", Config.Code);
        Param.SetRange(Type, Param.Type::Query);
        Sep := '?';
        if StrPos(Url, '?') > 0 then
            Sep := '&';
        if Param.FindSet() then
            repeat
                Url += Sep + Uri.EscapeDataString(Param.Name) + '=' + Uri.EscapeDataString(Param.Value);
                Sep := '&';
            until Param.Next() = 0;

        Request.SetRequestUri(Url);
        Request.Method := Format(Config."Http Method");
        Request.GetHeaders(ReqHeaders);

        // Header-Parameter
        Param.SetRange(Type, Param.Type::Header);
        if Param.FindSet() then
            repeat
                ReqHeaders.Add(Param.Name, Param.Value);
            until Param.Next() = 0;

        // Authentifizierung
        Secret := Config.GetSecret();
        case Config."Auth Type" of
            Config."Auth Type"::Basic:
                ReqHeaders.Add('Authorization', 'Basic ' + Base64.ToBase64(Config.Username + ':' + Secret));
            Config."Auth Type"::Bearer:
                ReqHeaders.Add('Authorization', 'Bearer ' + Secret);
            Config."Auth Type"::"API Key":
                ReqHeaders.Add(Config."API Key Header", Secret);
        end;

        // Body
        if Config."Http Method" in [Config."Http Method"::POST, Config."Http Method"::PUT, Config."Http Method"::PATCH] then begin
            Body := Config.GetRequestBody();
            if Body <> '' then begin
                Content.WriteFrom(Body);
                Content.GetHeaders(ContentHeaders);
                ContentHeaders.Remove('Content-Type');
                ContentHeaders.Add('Content-Type', Config."Content Type");
                Request.Content := Content;
            end;
        end;
    end;

    procedure StoreResponse(Config: Record "API Config Header"; var ResultHdr: Record "API Result Header"; ResponseText: Text)
    begin
        ParseResponse(Config, ResultHdr, ResponseText);
    end;

    local procedure ParseResponse(Config: Record "API Config Header"; var ResultHdr: Record "API Result Header"; ResponseText: Text)
    var
        Root: JsonToken;
        Data: JsonToken;
        Item: JsonToken;
        Arr: JsonArray;
        CfgField: Record "API Config Field";
        HasFields: Boolean;
        i: Integer;
        RowNo: Integer;
    begin
        CfgField.SetRange("Config Code", Config.Code);
        HasFields := not CfgField.IsEmpty();

        if not Root.ReadFrom(ResponseText) then begin
            ResultHdr."Error Message" := 'Antwort ist kein gueltiges JSON';
            exit;
        end;

        if Config."Result Root Path" <> '' then begin
            if not Root.SelectToken(Config."Result Root Path", Data) then begin
                ResultHdr."Error Message" := 'Result Root Path nicht gefunden';
                exit;
            end;
        end else
            Data := Root;

        if Data.IsArray() then begin
            Arr := Data.AsArray();
            for i := 0 to Arr.Count() - 1 do begin
                Arr.Get(i, Item);
                RowNo += 1;
                if not HasFields then
                    DiscoverFields(Config.Code, Item, '');
                WriteRow(Config, ResultHdr."Entry No.", RowNo, Item);
            end;
        end else begin
            RowNo := 1;
            if not HasFields then
                DiscoverFields(Config.Code, Data, '');
            WriteRow(Config, ResultHdr."Entry No.", RowNo, Data);
        end;
        ResultHdr."Row Count" := RowNo;
    end;

    local procedure DiscoverFields(ConfigCode: Code[20]; Token: JsonToken; ParentPath: Text)
    var
        CfgField: Record "API Config Field";
        Obj: JsonObject;
        ChildToken: JsonToken;
        KeyName: Text;
        JsonPath: Text;
    begin
        if not Token.IsObject() then
            exit;

        Obj := Token.AsObject();
        foreach KeyName in Obj.Keys() do begin
            Obj.Get(KeyName, ChildToken);
            if ParentPath = '' then
                JsonPath := '$.' + KeyName
            else
                JsonPath := ParentPath + '.' + KeyName;

            if ChildToken.IsObject() then
                DiscoverFields(ConfigCode, ChildToken, JsonPath)
            else begin
                CfgField.SetRange("Config Code", ConfigCode);
                CfgField.SetRange("JSON Path", JsonPath);
                if not CfgField.FindFirst() then begin
                    CfgField.Init();
                    CfgField."Config Code" := ConfigCode;
                    CfgField."Line No." := 0;
                    CfgField."JSON Path" := CopyStr(JsonPath, 1, MaxStrLen(CfgField."JSON Path"));
                    CfgField."Column Name" := CopyStr(KeyName, 1, MaxStrLen(CfgField."Column Name"));
                    CfgField.Enabled := true;
                    CfgField.Insert(true);
                end;
                CfgField.Reset();
            end;
        end;
    end;

    local procedure WriteRow(Config: Record "API Config Header"; EntryNo: Integer; RowNo: Integer; Row: JsonToken)
    var
        CfgField: Record "API Config Field";
        Obj: JsonObject;
        ValueToken: JsonToken;
        KeyName: Text;
        ColNo: Integer;
    begin
        CfgField.SetRange("Config Code", Config.Code);
        CfgField.SetRange(Enabled, true);
        if CfgField.FindSet() then begin
            // konfigurierte Felder
            repeat
                ColNo += 1;
                if Row.SelectToken(CfgField."JSON Path", ValueToken) then
                    InsertLine(EntryNo, RowNo, ColNo, GetColumnName(CfgField), TokenToText(ValueToken))
                else
                    InsertLine(EntryNo, RowNo, ColNo, GetColumnName(CfgField), '<Pfad nicht gefunden: ' + CfgField."JSON Path" + '>');
            until CfgField.Next() = 0;
        end else
            if Row.IsObject() then begin
                // keine Zuordnung konfiguriert: alle Felder der obersten Ebene speichern
                Obj := Row.AsObject();
                foreach KeyName in Obj.Keys() do begin
                    ColNo += 1;
                    Obj.Get(KeyName, ValueToken);
                    InsertLine(EntryNo, RowNo, ColNo, KeyName, TokenToText(ValueToken));
                end;
            end else
                InsertLine(EntryNo, RowNo, 1, 'Value', TokenToText(Row));
    end;

    local procedure GetColumnName(CfgField: Record "API Config Field"): Text
    begin
        if CfgField."Column Name" <> '' then
            exit(CfgField."Column Name");
        exit(CfgField."JSON Path");
    end;

    local procedure InsertLine(EntryNo: Integer; RowNo: Integer; ColNo: Integer; ColumnName: Text; Value: Text)
    var
        ResultLine: Record "API Result Line";
    begin
        ResultLine.Init();
        ResultLine."Entry No." := EntryNo;
        ResultLine."Row No." := RowNo;
        ResultLine."Column No." := ColNo;
        ResultLine."Column Name" := CopyStr(ColumnName, 1, MaxStrLen(ResultLine."Column Name"));
        ResultLine.Value := CopyStr(Value, 1, MaxStrLen(ResultLine.Value));
        if StrLen(Value) > MaxStrLen(ResultLine.Value) then
            ResultLine.SetFullValue(Value);
        ResultLine.Insert();
    end;

    local procedure TokenToText(Token: JsonToken) Result: Text
    var
        JValue: JsonValue;
    begin
        if Token.IsValue() then begin
            JValue := Token.AsValue();
            if JValue.IsNull() then
                exit('');
            exit(JValue.AsText());
        end;
        // Objekte/Arrays als rohes JSON ablegen
        Token.WriteTo(Result);
    end;
}
