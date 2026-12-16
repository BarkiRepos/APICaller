table 50100 "API Config Header"
{
    Caption = 'API Konfiguration';
    DataClassification = CustomerContent;

    fields
    {
        field(1; Code; Code[20]) { NotBlank = true; }
        field(2; Description; Text[100]) { }
        field(3; "Base URL"; Text[250]) { }
        field(4; Endpoint; Text[250]) { }
        field(5; "Http Method"; Enum "API Http Method") { }
        field(6; "Auth Type"; Enum "API Auth Type") { }
        field(7; Username; Text[100]) { }
        field(8; "Secret Key"; Guid) { Editable = false; }
        field(9; "API Key Header"; Text[50]) { InitValue = 'X-API-Key'; }
        field(10; "Content Type"; Text[50]) { InitValue = 'application/json'; }
        field(11; "Request Body"; Blob) { }
        field(12; "Result Root Path"; Text[250]) { }
        field(13; Enabled; Boolean) { InitValue = true; }
        field(14; "AI Search Prompt"; Text[2048]) { }
    }

    keys
    {
        key(PK; Code) { Clustered = true; }
    }

    trigger OnDelete()
    var
        Param: Record "API Config Param";
        CfgField: Record "API Config Field";
    begin
        Param.SetRange("Config Code", Code);
        Param.DeleteAll();
        CfgField.SetRange("Config Code", Code);
        CfgField.DeleteAll();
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

    procedure SetRequestBody(NewBody: Text)
    var
        OutStr: OutStream;
    begin
        Clear("Request Body");
        "Request Body".CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(NewBody);
    end;

    procedure GetRequestBody() Body: Text
    var
        InStr: InStream;
        Line: Text;
        LF: Text[1];
    begin
        LF[1] := 10;
        CalcFields("Request Body");
        if not "Request Body".HasValue() then
            exit('');
        "Request Body".CreateInStream(InStr, TextEncoding::UTF8);
        while not InStr.EOS() do begin
            InStr.ReadText(Line);
            if Body <> '' then
                Body += LF;
            Body += Line;
        end;
    end;
}

table 50101 "API Config Param"
{
    Caption = 'API Parameter';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Config Code"; Code[20]) { TableRelation = "API Config Header"; }
        field(2; "Line No."; Integer) { }
        field(3; Type; Enum "API Param Type") { }
        field(4; Name; Text[100]) { }
        field(5; Value; Text[250]) { }
    }

    keys
    {
        key(PK; "Config Code", "Line No.") { Clustered = true; }
    }

    trigger OnInsert()
    var
        Param: Record "API Config Param";
    begin
        if "Line No." = 0 then begin
            Param.SetRange("Config Code", "Config Code");
            if Param.FindLast() then
                "Line No." := Param."Line No." + 10000
            else
                "Line No." := 10000;
        end;
    end;
}

table 50102 "API Config Field"
{
    Caption = 'API Feld-Zuordnung';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Config Code"; Code[20]) { TableRelation = "API Config Header"; }
        field(2; "Line No."; Integer) { }
        field(3; "JSON Path"; Text[250]) { }
        field(4; "Column Name"; Text[100]) { }
        field(5; Enabled; Boolean) { InitValue = true; }
    }

    keys
    {
        key(PK; "Config Code", "Line No.") { Clustered = true; }
    }

    trigger OnInsert()
    var
        CfgField: Record "API Config Field";
    begin
        if "Line No." = 0 then begin
            CfgField.SetRange("Config Code", "Config Code");
            if CfgField.FindLast() then
                "Line No." := CfgField."Line No." + 10000
            else
                "Line No." := 10000;
        end;
    end;
}

