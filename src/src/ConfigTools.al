codeunit 50104 "API Config Mgt"
{
    // ---------------------------------------------------------------
    // Konfiguration kopieren
    // ---------------------------------------------------------------
    procedure CopyWithDialog(Source: Record "API Config Header")
    var
        CopyPage: Page "API Config Copy";
        NewConfig: Record "API Config Header";
        NewCode: Code[20];
    begin
        CopyPage.SetDefaults(Source.Code, Source.Description);
        if CopyPage.RunModal() <> Action::OK then
            exit;
        NewCode := CopyPage.GetNewCode();
        CopyConfig(Source.Code, NewCode, CopyPage.GetNewDescription());
        NewConfig.Get(NewCode);
        Page.Run(Page::"API Config Card", NewConfig);
    end;

    procedure CopyConfig(SourceCode: Code[20]; NewCode: Code[20]; NewDescription: Text[100])
    var
        Source: Record "API Config Header";
        Target: Record "API Config Header";
        SrcParam: Record "API Config Param";
        NewParam: Record "API Config Param";
        SrcField: Record "API Config Field";
        NewField: Record "API Config Field";
        Body: Text;
        Secret: Text;
    begin
        if NewCode = '' then
            Error('Bitte einen neuen Code angeben.');
        if Target.Get(NewCode) then
            Error('Die Konfiguration %1 existiert bereits.', NewCode);

        Source.Get(SourceCode);
        Body := Source.GetRequestBody();
        Secret := Source.GetSecret();

        Target.Init();
        Target.TransferFields(Source);
        Target.Code := NewCode;
        Target.Description := NewDescription;
        Clear(Target."Secret Key");
        Clear(Target."Request Body");
        Target.Insert(true);
        if Body <> '' then
            Target.SetRequestBody(Body);
        if Secret <> '' then
            Target.SetSecret(Secret);
        Target.Modify(true);

        SrcParam.SetRange("Config Code", SourceCode);
        if SrcParam.FindSet() then
            repeat
                NewParam := SrcParam;
                NewParam."Config Code" := NewCode;
                NewParam.Insert(true);
            until SrcParam.Next() = 0;

        SrcField.SetRange("Config Code", SourceCode);
        if SrcField.FindSet() then
            repeat
                NewField := SrcField;
                NewField."Config Code" := NewCode;
                NewField.Insert(true);
            until SrcField.Next() = 0;
    end;

    // ---------------------------------------------------------------
    // Feld-Zuordnung aus der zuletzt erfolgreichen Antwort erzeugen
    // ---------------------------------------------------------------
    // Zerlegt die gespeicherte Antwort vollstaendig in einzelne JSON-Pfade
    // (verschachtelte Objekte und die ersten Array-Elemente) und ersetzt die
    // bisherige Feld-Zuordnung der Konfiguration.
    procedure CreateFieldMappingFromLastResult(ConfigCode: Code[20]; var Capped: Boolean; var EntryNo: Integer): Integer
    var
        Config: Record "API Config Header";
        ResultHdr: Record "API Result Header";
        CfgField: Record "API Config Field";
        ResultLine: Record "API Result Line";
        APICaller: Codeunit "API Caller";
        Root: JsonToken;
        Data: JsonToken;
        Item: JsonToken;
        Arr: JsonArray;
        Paths: List of [Text];
        Body: Text;
        Path: Text;
        Limit: Integer;
        i: Integer;
        Created: Integer;
    begin
        Capped := false;
        EntryNo := 0;
        Config.Get(ConfigCode);

        ResultHdr.SetRange("Config Code", ConfigCode);
        ResultHdr.SetRange(Success, true);
        if not ResultHdr.FindLast() then
            Error('Es gibt noch kein erfolgreiches Ergebnis. Bitte die API zuerst ausfuehren.');

        Body := ReadResponseBody(ResultHdr);
        if Body = '' then
            Error('Fuer das letzte Ergebnis ist keine Antwort gespeichert.');
        if not Root.ReadFrom(Body) then
            Error('Die gespeicherte Antwort ist kein gueltiges JSON.');

        if Config."Result Root Path" <> '' then begin
            if not Root.SelectToken(Config."Result Root Path", Data) then
                Error('Result Root Path %1 wurde in der Antwort nicht gefunden.', Config."Result Root Path");
        end else
            Data := Root;

        if Data.IsArray() then begin
            // Mehrere Datensaetze: Pfade der ersten Datensaetze zusammenfuehren
            Arr := Data.AsArray();
            Limit := Arr.Count();
            if Limit > MaxRows() then
                Limit := MaxRows();
            for i := 0 to Limit - 1 do begin
                Arr.Get(i, Item);
                CollectPaths(Item, '$', 0, Paths, Capped);
            end;
        end else
            CollectPaths(Data, '$', 0, Paths, Capped);

        CfgField.SetRange("Config Code", ConfigCode);
        CfgField.DeleteAll();

        foreach Path in Paths do
            if StrLen(Path) <= MaxStrLen(CfgField."JSON Path") then begin
                CfgField.Init();
                CfgField."Config Code" := ConfigCode;
                CfgField."Line No." := 0;
                CfgField."JSON Path" := CopyStr(Path, 1, MaxStrLen(CfgField."JSON Path"));
                CfgField."Column Name" := CopyStr(ColumnNameOf(Path), 1, MaxStrLen(CfgField."Column Name"));
                CfgField.Enabled := true;
                CfgField.Insert(true);
                Created += 1;
            end;

        // Ergebniszeilen dieses Ergebnisses mit der neuen Zuordnung neu aufbauen.
        // Die OCR-Textbloecke (ab Spalte 1000) bleiben erhalten.
        ResultLine.SetRange("Entry No.", ResultHdr."Entry No.");
        ResultLine.SetFilter("Column No.", '<1000');
        ResultLine.DeleteAll();
        APICaller.StoreResponse(Config, ResultHdr, Body);
        ResultHdr.Modify();
        EntryNo := ResultHdr."Entry No.";
        exit(Created);
    end;

    local procedure CollectPaths(Token: JsonToken; Path: Text; Depth: Integer; var Paths: List of [Text]; var Capped: Boolean)
    var
        Obj: JsonObject;
        Arr: JsonArray;
        Child: JsonToken;
        KeyName: Text;
        i: Integer;
        Limit: Integer;
    begin
        if Paths.Count() >= MaxFields() then begin
            Capped := true;
            exit;
        end;
        if Depth >= MaxDepth() then begin
            AddPath(Paths, Path);
            exit;
        end;

        case true of
            Token.IsObject():
                begin
                    Obj := Token.AsObject();
                    if Obj.Keys().Count() = 0 then
                        AddPath(Paths, Path)
                    else
                        foreach KeyName in Obj.Keys() do begin
                            Obj.Get(KeyName, Child);
                            CollectPaths(Child, Path + KeySegment(KeyName), Depth + 1, Paths, Capped);
                        end;
                end;
            Token.IsArray():
                begin
                    Arr := Token.AsArray();
                    Limit := Arr.Count();
                    if Limit > MaxArrayItems() then
                        Limit := MaxArrayItems();
                    if Limit = 0 then
                        AddPath(Paths, Path)
                    else
                        for i := 0 to Limit - 1 do begin
                            Arr.Get(i, Child);
                            CollectPaths(Child, Path + '[' + Format(i) + ']', Depth + 1, Paths, Capped);
                        end;
                end;
            else
                AddPath(Paths, Path);
        end;
    end;

    local procedure AddPath(var Paths: List of [Text]; Path: Text)
    begin
        if not Paths.Contains(Path) then
            Paths.Add(Path);
    end;

    local procedure KeySegment(KeyName: Text): Text
    begin
        // Normale Namen: .name   -   Namen mit Sonderzeichen: ['name']
        if (KeyName <> '') and (DelChr(LowerCase(KeyName), '=', 'abcdefghijklmnopqrstuvwxyz0123456789_-') = '') then
            exit('.' + KeyName);
        exit('[''' + KeyName + ''']');
    end;

    local procedure ColumnNameOf(Path: Text): Text
    begin
        if CopyStr(Path, 1, 2) = '$.' then
            Path := CopyStr(Path, 3);
        if (Path = '$') or (Path = '') then
            exit('Value');
        exit(Path);
    end;

    local procedure ReadResponseBody(var ResultHdr: Record "API Result Header") Body: Text
    var
        InStr: InStream;
        Line: Text;
        LF: Text[1];
    begin
        LF[1] := 10;
        ResultHdr.CalcFields("Response Body");
        if not ResultHdr."Response Body".HasValue() then
            exit('');
        ResultHdr."Response Body".CreateInStream(InStr, TextEncoding::UTF8);
        while not InStr.EOS() do begin
            InStr.ReadText(Line);
            if Body <> '' then
                Body += LF;
            Body += Line;
        end;
    end;

    local procedure MaxFields(): Integer
    begin
        exit(400);
    end;

    local procedure MaxDepth(): Integer
    begin
        exit(10);
    end;

    local procedure MaxArrayItems(): Integer
    begin
        exit(5);
    end;

    local procedure MaxRows(): Integer
    begin
        exit(20);
    end;
}

page 50111 "API Config Copy"
{
    Caption = 'API Konfiguration kopieren';
    PageType = StandardDialog;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            field(NewCode; NewCode)
            {
                Caption = 'Neuer Code';
                NotBlank = true;
            }
            field(NewDescription; NewDescription)
            {
                Caption = 'Neue Beschreibung';
            }
        }
    }

    var
        NewCode: Code[20];
        NewDescription: Text[100];

    procedure SetDefaults(SourceCode: Code[20]; SourceDescription: Text[100])
    begin
        NewCode := CopyStr(SourceCode + '_KOPIE', 1, MaxStrLen(NewCode));
        NewDescription := SourceDescription;
    end;

    procedure GetNewCode(): Code[20]
    begin
        exit(NewCode);
    end;

    procedure GetNewDescription(): Text[100]
    begin
        exit(NewDescription);
    end;
}
