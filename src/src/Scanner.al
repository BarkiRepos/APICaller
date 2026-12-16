enum 50104 "Scanner Direction"
{
    Extensible = false;
    value(0; Receipt) { Caption = 'Zugang'; }
    value(1; Issue) { Caption = 'Abgang'; }
}

table 50113 "Scanner Movement"
{
    DataClassification = CustomerContent;
    fields
    {
        field(1; "Request Id"; Guid) { }
        field(2; "Item No."; Code[20]) { TableRelation = Item; }
        field(3; "Location Code"; Code[10]) { TableRelation = Location; }
        field(4; Quantity; Decimal) { DecimalPlaces = 0 : 5; }
        field(5; Direction; Enum "Scanner Direction") { }
        field(6; "Posting Date"; Date) { }
        field(7; "Document No."; Code[20]) { }
        field(8; "Posted By"; Text[50]) { Editable = false; }
    }
    keys { key(PK; "Request Id") { Clustered = true; } }
    trigger OnInsert()
    var
        Posting: Codeunit "Scanner Posting";
    begin
        if IsNullGuid("Request Id") then
            Error('Eine eindeutige Buchungs-ID ist erforderlich.');
        Posting.Post(Rec);
        "Posted By" := CopyStr(UserId(), 1, MaxStrLen("Posted By"));
    end;
}

codeunit 50106 "Scanner Posting"
{
    procedure Post(var Movement: Record "Scanner Movement")
    var
        Item: Record Item;
        Location: Record Location;
        JournalLine: Record "Item Journal Line" temporary;
        SourceCodeSetup: Record "Source Code Setup";
        PostLine: Codeunit "Item Jnl.-Post Line";
    begin
        Movement.TestField("Item No.");
        Movement.TestField("Posting Date");
        if Movement.Quantity <= 0 then
            Error('Die Menge muss größer als null sein.');
        Item.Get(Movement."Item No.");
        Item.TestField(Type, Item.Type::Inventory);
        Item.TestField(Blocked, false);
        if Item."Item Tracking Code" <> '' then
            Error('Artikel mit Chargen- oder Seriennummern bitte über das Artikelbuchblatt buchen.');
        if Movement."Location Code" <> '' then begin
            Location.Get(Movement."Location Code");
            if Location."Bin Mandatory" or Location."Directed Put-away and Pick" then
                Error('Dieser Lagerort erfordert Lagerplatz- oder Lagerprozesse. Bitte das Lagerbuchblatt verwenden.');
        end;
        // Lock the item before checking stock and posting to serialize scanner requests.
        Item.LockTable();
        Item.Get(Movement."Item No.");
        Item.SetRange("Location Filter", Movement."Location Code");
        Item.SetRange("Variant Filter", '');
        Item.CalcFields(Inventory);
        if (Movement.Direction = Movement.Direction::Issue) and (Movement.Quantity > Item.Inventory) then
            Error('Nicht genügend Bestand. Verfügbar: %1 %2.', Item.Inventory, Item."Base Unit of Measure");
        SourceCodeSetup.Get();
        JournalLine.Init();
        JournalLine."Line No." := 10000;
        JournalLine.Validate("Posting Date", Movement."Posting Date");
        if Movement.Direction = Movement.Direction::Receipt then
            JournalLine.Validate("Entry Type", JournalLine."Entry Type"::"Positive Adjmt.")
        else
            JournalLine.Validate("Entry Type", JournalLine."Entry Type"::"Negative Adjmt.");
        Movement."Document No." := CopyStr(DelChr(Format(Movement."Request Id"), '=', '{}-'), 1, 20);
        JournalLine."Document No." := Movement."Document No.";
        JournalLine.Validate("Item No.", Movement."Item No.");
        JournalLine.Validate("Location Code", Movement."Location Code");
        JournalLine.Validate("Unit of Measure Code", Item."Base Unit of Measure");
        JournalLine.Validate(Quantity, Movement.Quantity);
        JournalLine."Source Code" := SourceCodeSetup."Item Journal";
        if not PostLine.RunWithCheck(JournalLine) then
            Error('Die Buchung wurde nicht durchgeführt.');
    end;
}

page 50117 "Scanner Items API"
{
    PageType = API;
    APIPublisher = 'barki'; APIGroup = 'scanner'; APIVersion = 'v1.0';
    EntityName = 'scannerItem'; EntitySetName = 'scannerItems';
    SourceTable = Item; ODataKeyFields = SystemId;
    InsertAllowed = false; ModifyAllowed = false; DeleteAllowed = false;
    SourceTableView = where(Type = const(Inventory));
    layout
    {
        area(Content)
        {
            repeater(Items)
            {
                field(id; Rec.SystemId) { }
                field(number; Rec."No.") { }
                field(description; Rec.Description) { }
                field(baseUnit; Rec."Base Unit of Measure") { }
                field(inventory; Rec.Inventory) { }
                field(locationFilter; Rec."Location Filter") { }
                field(variantFilter; Rec."Variant Filter") { }
                field(blocked; Rec.Blocked) { }
            }
        }
    }
    trigger OnAfterGetRecord()
    begin
        Rec.CalcFields(Inventory);
    end;
}

page 50118 "Scanner Movements API"
{
    PageType = API;
    APIPublisher = 'barki'; APIGroup = 'scanner'; APIVersion = 'v1.0';
    EntityName = 'scannerMovement'; EntitySetName = 'scannerMovements';
    SourceTable = "Scanner Movement"; ODataKeyFields = "Request Id";
    DelayedInsert = true; ModifyAllowed = false; DeleteAllowed = false;
    layout
    {
        area(Content)
        {
            repeater(Movements)
            {
                field(id; Rec."Request Id") { }
                field(itemNumber; Rec."Item No.") { }
                field(locationCode; Rec."Location Code") { }
                field(quantity; Rec.Quantity) { }
                field(direction; Rec.Direction) { }
                field(postingDate; Rec."Posting Date") { }
                field(documentNumber; Rec."Document No.") { Editable = false; }
                field(postedBy; Rec."Posted By") { Editable = false; }
                field(createdAt; Rec.SystemCreatedAt) { Editable = false; }
            }
        }
    }
}

page 50119 "Scanner Barcodes API"
{
    PageType = API;
    APIPublisher = 'barki'; APIGroup = 'scanner'; APIVersion = 'v1.0';
    EntityName = 'scannerBarcode'; EntitySetName = 'scannerBarcodes';
    SourceTable = "Item Reference"; ODataKeyFields = SystemId;
    SourceTableView = where("Reference Type" = const("Bar Code"));
    InsertAllowed = false; ModifyAllowed = false; DeleteAllowed = false;
    layout
    {
        area(Content)
        {
            repeater(Barcodes)
            {
                field(id; Rec.SystemId) { }
                field(barcode; Rec."Reference No.") { }
                field(itemNumber; Rec."Item No.") { }
                field(variantCode; Rec."Variant Code") { }
                field(unitCode; Rec."Unit of Measure") { }
            }
        }
    }
}

permissionset 50102 "LAGER SCANNER"
{
    Assignable = true;
    Caption = 'Mobiler Lagerscanner';
    Permissions = tabledata "Scanner Movement" = RI,
        table "Scanner Movement" = X,
        codeunit "Scanner Posting" = X,
        page "Scanner Items API" = X,
        page "Scanner Movements API" = X,
        page "Scanner Barcodes API" = X,
        tabledata Item = R, tabledata "Item Reference" = R,
        tabledata Location = R, tabledata "Source Code Setup" = R;
    // Standard inventory posting permissions must additionally be assigned to the user.
}
