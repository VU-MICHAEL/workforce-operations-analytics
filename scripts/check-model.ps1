param([Parameter(Mandatory)][int]$Port)
$ErrorActionPreference='Stop'
$ide='C:\Program Files\Microsoft SQL Server Management Studio 22\Release\Common7\IDE'
Add-Type -Path "$ide\Microsoft.AnalysisServices.AdomdClient.dll"
$c=New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$Port")
try{
$c.Open()
$q=$c.CreateCommand()
$q.CommandText='EVALUATE ROW("Received",[Requests],"Eligible",[Eligible requests],"Met",[On time],"Missed",[Misses],"Uncovered",[Short hours],"Service",[Service rate],"Flags",[Four week flags])'
$dt=New-Object System.Data.DataTable
$dt.Load($q.ExecuteReader());$dt | Format-Table
$q.CommandText=@"
EVALUATE
SUMMARIZECOLUMNS('Calendar'[WorkDate],Queues[QueueName],Periods[Period],
"Requests",[Requests],"Eligible",[Eligible requests],"Met",[On time],"Minutes",SUM(Coverage[Worked]),"Gap",SUM(Coverage[Shortage]),"Flag",[Flagged blocks])
"@
$blocks=$q.ExecuteReader()
$expect=@{}
foreach($row in Import-Csv "$PSScriptRoot/../data/Blocks.csv"){
 $expect[$row.WorkDate.Substring(0,10)+$row.QueueName+$row.Period]=$row
}
while($blocks.Read()){
 $row=$blocks
 $id=$row[0].ToString('yyyy-MM-dd')+$row[1]+$row[2]
 $ref=$expect[$id]
 if(!$ref -or $row[3] -ne $ref.Received -or $row[4] -ne $ref.Eligible -or $row[5] -ne $ref.Met -or $row[6] -ne $ref.Worked -or $row[7] -ne $ref.Shortage -or $row[8] -ne $ref.Flag){throw "Block mismatch $id"}
 $expect.Remove($id)
}
if($expect.Count){throw 'Skipped keys'}
'All 546 DAX groups matched the SQL export.'
}finally{$c.Close()}
