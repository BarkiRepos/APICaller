table 50103 "API Result Header"
{
    Caption = 'API Ergebnis';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer) { AutoIncrement = true; }
        field(2; "Config Code"; Code[20]) { TableRelation = "API Config Header"; }
        field(3; "Executed At"; DateTime) { }
        field(4; "HTTP Status"; Integer) { }
        field(5; Success; Boolean) { }
        field(6; "Error Message"; Text[250]) { }
        field(7; "Row Count"; Integer) { }
        field(8; "Response Body"; Blob) { }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }

    trigger OnDelete()
    var
        ResultLine: Record "API Result Line";
    begin
        ResultLine.SetRange("Entry No.", "Entry No.");
        ResultLine.DeleteAll();
    end;

    procedure SetResponseBody(Body: Text)
    var
        OutStr: OutStream;
    begin
        Clear("Response Body");
        "Response Body".CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(Body);
    end;

    procedure DownloadResponse()
    var
        InStr: InStream;
        FileName: Text;
    begin
        CalcFields("Response Body");
        if not "Response Body".HasValue() then
            Error('Keine Antwort gespeichert.');
        FileName := 'response_' + Format("Entry No.") + '.json';
        "Response Body".CreateInStream(InStr, TextEncoding::UTF8);
        DownloadFromStream(InStr, 'Antwort', '', '', FileName);
    end;
}

table 50104 "API Result Line"
{
    Caption = 'API Ergebniszeile';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer) { TableRelation = "API Result Header"; }
        field(2; "Row No."; Integer) { }
        field(3; "Column No."; Integer) { }
        field(4; "Column Name"; Text[100]) { }
        field(5; Value; Text[2048]) { }
        field(6; "Full Value"; Blob) { }
    }

    keys
    {
        key(PK; "Entry No.", "Row No.", "Column No.") { Clustered = true; }
    }

    procedure SetFullValue(NewValue: Text)
    var
        OutStr: OutStream;
    begin
        Clear("Full Value");
        "Full Value".CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(NewValue);
    end;

    // Liefert den vollstaendigen Wert (Blob), sonst den gespeicherten Value
    procedure GetFullValue() FullText: Text
    var
        InStr: InStream;
        Line: Text;
        LF: Text[1];
    begin
        LF[1] := 10;
        CalcFields("Full Value");
        if not "Full Value".HasValue() then
            exit(Value);
        "Full Value".CreateInStream(InStr, TextEncoding::UTF8);
        while not InStr.EOS() do begin
            InStr.ReadText(Line);
            if FullText <> '' then
                FullText += LF;
            FullText += Line;
        end;
    end;

    procedure DownloadValue()
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        FileName: Text;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(GetFullValue());
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        FileName := 'wert_' + Format("Entry No.", 0, 9) + '_' + Format("Row No.", 0, 9) + '_' + Format("Column No.", 0, 9) + '.txt';
        DownloadFromStream(InStr, 'Wert', '', '', FileName);
    end;
}
