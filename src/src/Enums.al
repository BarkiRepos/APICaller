enum 50100 "API Http Method"
{
    Extensible = true;
    value(0; GET) { }
    value(1; POST) { }
    value(2; PUT) { }
    value(3; PATCH) { }
    value(4; DELETE) { }
}

enum 50101 "API Auth Type"
{
    Extensible = true;
    value(0; None) { }
    value(1; Basic) { }
    value(2; Bearer) { }
    value(3; "API Key") { }
}

enum 50102 "API Param Type"
{
    Extensible = true;
    value(0; Query) { }
    value(1; Header) { }
}

enum 50103 "AI Finance Period"
{
    Extensible = false;
    value(0; ThisMonth) { Caption = 'Aktueller Monat'; }
    value(1; LastMonth) { Caption = 'Letzter Monat'; }
    value(2; ThisYear) { Caption = 'Laufendes Jahr'; }
    value(3; LastYear) { Caption = 'Letztes Jahr'; }
    value(4; AllTime) { Caption = 'Gesamter Zeitraum'; }
}
