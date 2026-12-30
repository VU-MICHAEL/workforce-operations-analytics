$ErrorActionPreference='Stop'
Set-Location (Split-Path $PSScriptRoot)
$c=New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=WorkforceOperations;Integrated Security=True'
try{
 $c.Open()
 $tx=$c.BeginTransaction()
 $q=$c.CreateCommand()
 $q.Transaction=$tx
 foreach($f in 'sql/01-schema.sql','sql/02-seed.sql'){
 $sql=Get-Content -Raw $f
 foreach($name in 'ops','rpt','audit','staging'){
 $sql=$sql -replace "\b$name\b",("replay_"+$name)
 }
 $q.CommandText=$sql
 $null=$q.ExecuteNonQuery()
 }
 foreach($table in 'Agent','Queue','Block','Assignment','Requirement','Shift','Attendance','Ticket'){
 $q.CommandText="IF EXISTS(SELECT * FROM replay_ops.$table EXCEPT SELECT * FROM ops.$table) OR EXISTS(SELECT * FROM ops.$table EXCEPT SELECT * FROM replay_ops.$table) THROW 51100,'Replay mismatch',1;"
 $null=$q.ExecuteNonQuery()
 "$table reproduced exactly"
 }
 $tx.Rollback()
}finally{$c.Dispose()}
