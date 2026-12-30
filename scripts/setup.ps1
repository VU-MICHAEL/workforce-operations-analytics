$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$c=New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=True;Connect Timeout=10'
function Invoke-PortfolioSql([string]$sql){
    $cmd=$c.CreateCommand()
    $cmd.CommandText=$sql
    try { $cmd.ExecuteScalar() } finally { $cmd.Dispose() }
}
try {
    $c.Open()
    if (!(Invoke-PortfolioSql "SELECT COALESCE(DB_ID('WorkforceOperations'),0)")){
        Invoke-PortfolioSql 'CREATE DATABASE WorkforceOperations'
    }
    $c.ChangeDatabase('WorkforceOperations')
    if (!(Invoke-PortfolioSql "SELECT COALESCE(OBJECT_ID('audit.PortfolioVersion','U'),0)")){
        if (Invoke-PortfolioSql "SELECT COUNT(*) FROM sys.objects WHERE is_ms_shipped=0"){
            throw 'Existing non-project objects detected. Stopping without modifying them.'
        }
        Invoke-PortfolioSql (Get-Content -Raw (Join-Path $root 'sql/01-schema.sql'))
    }
    Invoke-PortfolioSql (Get-Content -Raw (Join-Path $root 'tests/01-schema.sql'))
    Invoke-PortfolioSql (Get-Content -Raw (Join-Path $root 'tests/02-constraints.sql'))
} finally { $c.Dispose() }
