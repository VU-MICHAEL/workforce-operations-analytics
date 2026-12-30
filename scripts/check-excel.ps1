$ErrorActionPreference='Stop'
Set-Location (Split-Path $PSScriptRoot)
$x=New-Object -ComObject Excel.Application
$x.DisplayAlerts=$false
try{
$b=$x.Workbooks.Open((Resolve-Path 'excel/Operations.xlsx').Path,0,$true)
$b.RefreshAll()
$x.CalculateUntilAsyncQueriesDone()
$x.CalculateFull()
$s=$b.Sheets.Item('Review')
foreach($i in 2..8){if($b.Sheets.Item('Audit').Range("C$i").Text -ne 'PASS'){throw 'Audit failed'}}
if($s.Range('B9').Value2 -ne 24001 -or $s.Range('D9').Value2 -ne 2150 -or $s.Range('F9').Value2 -ne 236){throw 'Wrong release'}
foreach($page in $b.Worksheets){
 if($x.WorksheetFunction.CountIf($page.UsedRange,'#REF!') -or $x.WorksheetFunction.CountIf($page.UsedRange,'#VALUE!') -or $x.WorksheetFunction.CountIf($page.UsedRange,'#N/A')){throw $page.Name}
 Write-Host $page.Name $page.UsedRange.Rows.Count
}
$rows=$b.Sheets.Item('Blocks').UsedRange.Value2
$expected=@{}
foreach($row in Import-Csv data/Blocks.csv){$expected[$row.WorkDate.Substring(0,10)+$row.QueueName+$row.Period]=$row}
for($i=2;$i -le 547;$i++){
 $key=[datetime]::FromOADate($rows[$i,1]).ToString('yyyy-MM-dd')+$rows[$i,4]+$rows[$i,5]
 $r=$expected[$key]
 if(!$r -or $rows[$i,19] -ne $r.Shortage -or $rows[$i,12] -ne $r.Received -or $rows[$i,14] -ne $r.Met -or $rows[$i,8] -ne $r.Worked){throw "Mismatch $key"}
 $expected.Remove($key)
}
'546 Excel groups verified after Refresh All'
$trial=$b.Sheets.Item('Trial')
foreach($case in @(@(2,12,11),@(0,16,7),@(4,4,19),@(10,0,23))){
 $trial.Range('B4').Value2=[double]$case[0]
 $x.CalculateFull()
 if($trial.Range('G12').Value2 -ne $case[1] -or $trial.Range('H12').Value2 -ne $case[2] -or $trial.Range('D12').Value2 -ne 311 -or $trial.Range('E12').Value2 -ne 199){throw "Trial failed at $case"}
 Write-Host "Reserve, shifted and remaining hours: $case"
}
$pl=$b.Sheets.Item('Planner')

$pl.Range('D2').Value2=[double]($pl.Range('D2').Value2+1)
$x.CalculateFull()
if($b.Sheets.Item('Audit').Range('C2').Text -ne 'CHECK'){throw 'Planner discrepancy went undetected'}
'One-minute variance detected. Closing without saving the mutation.'
}finally{if($b){$b.Close($false)};$x.Quit()}

