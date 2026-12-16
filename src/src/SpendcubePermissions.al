permissionset 50101 "SPENDCUBE EXTRACT"
{
    Assignable = true;
    Caption = 'Spendcube invoice extraction';
    Permissions =
        tabledata "Spendcube Setup" = RIMD,
        tabledata "Spendcube Invoice Row" = RIMD,
        table "Spendcube Setup" = X,
        table "Spendcube Invoice Row" = X,
        page "Spendcube Setup" = X,
        page "Spendcube Invoice Rows" = X,
        page "Spendcube Invoice API" = X,
        codeunit "Spendcube Extraction" = X,
        tabledata "Purch. Inv. Header" = R,
        tabledata "Purch. Inv. Line" = R,
        tabledata "Purch. Rcpt. Header" = R,
        tabledata "Purch. Rcpt. Line" = R,
        tabledata Vendor = R,
        tabledata Item = R,
        tabledata "Item Category" = R,
        tabledata Location = R,
        tabledata "G/L Account" = R,
        tabledata "Job Task" = R,
        tabledata "Vendor Ledger Entry" = R,
        tabledata "General Ledger Setup" = R,
        tabledata "Company Information" = R,
        tabledata "Currency Exchange Rate" = R,
        tabledata Currency = R,
        tabledata Dimension = R,
        tabledata "Dimension Set Entry" = R,
        tabledata "Dimension Value" = R,
        table "Excel Buffer" = X;
}
