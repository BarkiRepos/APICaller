page 50112 "API Result Line Preview"
{
    Caption = 'Vorschau';
    PageType = CardPart;
    SourceTable = "API Result Line";
    ApplicationArea = All;
    Editable = false;

    layout
    {
        area(Content)
        {
            field("Column Name"; Rec."Column Name") { }
            field(PreviewText; PreviewText)
            {
                Caption = 'Wert';
                ShowCaption = false;
                MultiLine = true;
            }
        }
    }

    var
        PreviewText: Text;

    trigger OnAfterGetRecord()
    begin
        PreviewText := Rec.GetFullValue();
    end;
}

page 50113 "API Result Value"
{
    Caption = 'API Wert';
    PageType = Card;
    SourceTable = "API Result Line";
    ApplicationArea = All;
    Editable = false;

    layout
    {
        area(Content)
        {
            group(Info)
            {
                Caption = 'Feld';
                field("Entry No."; Rec."Entry No.") { }
                field("Row No."; Rec."Row No.") { }
                field("Column Name"; Rec."Column Name") { }
            }
            group(ValueGroup)
            {
                Caption = 'Wert';
                field(FullText; FullText)
                {
                    Caption = 'Wert';
                    ShowCaption = false;
                    MultiLine = true;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(DownloadValue)
            {
                Caption = 'Als Datei herunterladen';
                Image = Download;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                begin
                    Rec.DownloadValue();
                end;
            }
        }
    }

    var
        FullText: Text;

    trigger OnAfterGetRecord()
    begin
        FullText := Rec.GetFullValue();
    end;
}
