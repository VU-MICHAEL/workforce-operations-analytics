$ErrorActionPreference='Stop'
Set-Location (Split-Path $PSScriptRoot)
& ./scripts/setup.ps1
$c=New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=WorkforceOperations;Integrated Security=True'
function Read-Report($sql){
 $cmd=$c.CreateCommand()
 $cmd.CommandText=$sql
 $dt=New-Object System.Data.DataTable
 try{$dt.Load($cmd.ExecuteReader());$dt.Rows}finally{$cmd.Dispose()}
}
try{
 $c.Open()
 foreach($file in 'sql/02-seed.sql','sql/03-report.sql','tests/03-release.sql','tests/04-boundaries.sql'){
 foreach($batch in ((Get-Content -Raw $file) -split '(?m)^GO\s*$')){if($batch.Trim()){Read-Report $batch}}
 }
 New-Item -Force -ItemType Directory data,data/planner | Out-Null
 $sources=[ordered]@{Calendar='rpt.Calendar ORDER BY WorkDate';Queues='ops.Queue ORDER BY QueueID';Periods="(SELECT BlockID,IIF(BlockID=1,'AM','PM') Period FROM ops.Block) p ORDER BY BlockID";Coverage='rpt.Coverage ORDER BY WorkDate,QueueID,BlockID';Tickets='rpt.Tickets ORDER BY TicketID';Shifts='rpt.Shifts ORDER BY ShiftID';Blocks='rpt.Blocks ORDER BY WorkDate,QueueName,Period';Priority='rpt.Priority ORDER BY WeekNo,PriorityRank';Agents='ops.Agent ORDER BY AgentID';Assignments='ops.Assignment ORDER BY AssignmentID'}
 foreach($key in $sources.Keys){
 $rows=Read-Report ("SELECT * FROM "+$sources[$key])
 $cols=foreach($col in $rows[0].Table.Columns){$n=$col.ColumnName;if($col.DataType.Name -eq 'DateTime'){@{n=$n;e={if($_[$n] -is [datetime]){$_[$n].ToString('yyyy-MM-ddTHH:mm:ss')}}.GetNewClosure()}}else{$n}}
 $rows | Select-Object $cols | Export-Csv "data/$key.csv" -NoTypeInformation
 "$key $($rows.Count)"
 }
 foreach($w in 1..13){
 Read-Report "SELECT CONVERT(char(10),WorkDate,23) WorkDate,QueueName,MAX(IIF(Period='AM',Required,NULL)) AM,MAX(IIF(Period='PM',Required,NULL)) PM FROM rpt.Blocks WHERE WeekNo=$w GROUP BY WorkDate,QueueName ORDER BY WorkDate,QueueName" | Export-Csv "data/planner/week-$w.csv" -NoTypeInformation
 }
 Read-Report 'SELECT * FROM rpt.Priority WHERE WeekNo=13' | Format-Table
 Read-Report 'SELECT SUM(Eligible) Eligible,SUM(Met) Met,SUM(Worked) Worked,SUM(Shortage) Shortage,SUM(Lost) Lost,SUM(Planned) Planned FROM rpt.Blocks' | Format-Table
}finally{$c.Dispose()}
