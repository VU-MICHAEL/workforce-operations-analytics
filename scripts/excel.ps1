$ErrorActionPreference='Stop'
Set-Location (Split-Path $PSScriptRoot)
$x=New-Object -ComObject Excel.Application
$x.Visible=$false
$x.DisplayAlerts=$false
function Add-Page($name){
 $page=$book.Worksheets.Add([Type]::Missing,$book.Worksheets.Item($book.Worksheets.Count))
 $page.Name=$name
 $x.ActiveWindow.DisplayGridlines=$false
 return $page
}
function Add-Feed($name,$m){
 $s=Add-Page $name
 $null=$book.Queries.Add($name,$m)
 $conn='OLEDB;Provider=Microsoft.Mashup.OleDb.1;Data Source=$Workbook$;Location='+$name+';Extended Properties=""'
 $lo=$s.ListObjects.Add(0,$conn,$true,1,$s.Range('A1'))
 $lo.Name='t'+$name
 $lo.QueryTable.CommandType=2
 $lo.QueryTable.CommandText='SELECT * FROM ['+$name+']'
 $lo.QueryTable.BackgroundQuery=$false
 $null=$lo.QueryTable.Refresh($false)
 $lo.TableStyle='TableStyleMedium4'
 $s.UsedRange.Columns.AutoFit()|Out-Null
 $x.ActiveWindow.SplitRow=1
 $x.ActiveWindow.FreezePanes=$true
 Write-Host "$name $($lo.ListRows.Count)"
 return $lo
}
function Encode-File($file){
 $bytes=[IO.File]::ReadAllBytes((Resolve-Path $file))
 $mem=New-Object IO.MemoryStream
 $zip=New-Object IO.Compression.DeflateStream($mem,[IO.Compression.CompressionMode]::Compress)
 $zip.Write($bytes,0,$bytes.Length);$zip.Dispose()
 [Convert]::ToBase64String($mem.ToArray())
}
try{
 $book=$x.Workbooks.Open((Join-Path $PWD 'scripts/ReviewLayout.xlsx'),0,$true)
 $s=$book.Sheets.Item(1)
 $s.Columns.Item(1).ColumnWidth=25
 $s.Range('B:H').ColumnWidth=16
 $s.Range('A28:H30').Font.Size=10
 $s.Range('A28:H30').RowHeight=24
 $m='let Source=Table.PromoteHeaders(Csv.Document(Binary.Decompress(Binary.FromText("'+(Encode-File data/Blocks.csv)+'", BinaryEncoding.Base64), Compression.Deflate), [Delimiter=",", Encoding=65001])), Typed=Table.TransformColumnTypes(Source, {{"WorkDate", type datetime}, {"WeekNo", Int64.Type},{"Required", Int64.Type},{"Planned", Int64.Type},{"Worked", Int64.Type},{"Lost", Int64.Type},{"OtherLost", Int64.Type},{"Shortage", Int64.Type},{"Received", Int64.Type},{"Eligible", Int64.Type},{"Met", Int64.Type},{"Flag", Int64.Type}}) in Typed'
 $lo=Add-Feed Blocks $m
 $lo.ListColumns.Item(1).DataBodyRange.NumberFormat='yyyy-mm-dd'
 $files=(Get-ChildItem data/planner/*.csv | ForEach-Object {'"'+(Encode-File $_.FullName)+'"'}) -join ','
 $planner=Add-Feed Planner ('let Inputs={'+$files+'}, Source=Table.Combine(List.Transform(Inputs,each Table.PromoteHeaders(Csv.Document(Binary.Decompress(Binary.FromText(_,BinaryEncoding.Base64),Compression.Deflate),[Delimiter=",",Encoding=65001])))), Blocks=Table.Unpivot(Source,{"AM","PM"},"Period","Minutes"), Typed=Table.TransformColumnTypes(Blocks,{{"Minutes",Int64.Type}}), Keyed=Table.AddColumn(Typed,"LookupKey",each [WorkDate]&[QueueName]&[Period]) in Keyed')
 $model=Get-Content powerbi/Workforce.SemanticModel/model.bim -Raw|ConvertFrom-Json
 $m=($model.model.tables | Where-Object name -eq Tickets).partitions[0].source.expression -join [Environment]::NewLine
 $t=Add-Feed Tickets $m
 $t.ListColumns.Item(5).Range.EntireColumn.ColumnWidth=24
 $t.ListColumns.Item(6).Range.EntireColumn.ColumnWidth=27
 $t.Range.Worksheet.Range('E:F').NumberFormat='yyyy-mm-dd hh:mm:ss'
 $field=$t.ListColumns.Add();$field.Name='VerifiedMet'
 $field.DataBodyRange.Formula='=IF(AND([@Eligible]=1,ISNUMBER([@FirstHumanResponseUTC]),ROUND(([@FirstHumanResponseUTC]-[@OpenedUTC])*86400,0)<=7200),1,0)'
 $field.Range.EntireColumn.ColumnWidth=18
 foreach($pair in @(
 @('KeyText','=TEXT([@WorkDate],"yyyy-mm-dd")&[@QueueName]&[@Period]'),
 @('PlanMinutes','=XLOOKUP([@KeyText],tPlanner[LookupKey],tPlanner[Minutes],-1)'),
 @('KeyCount','=COUNTIF(tPlanner[LookupKey],[@KeyText])'),
 @('RebuiltGap','=MAX(0,[@PlanMinutes]-[@Worked])'),
 @('Mismatch','=--OR([@KeyCount]<>1,[@Required]<>[@PlanMinutes],[@Shortage]<>[@RebuiltGap],[@Worked]+[@Lost]+[@OtherLost]<>[@Planned])')
 )){
 $field=$lo.ListColumns.Add();$field.Name=$pair[0];$field.DataBodyRange.Formula2=$pair[1]
 }
 $lo.Range.EntireColumn.AutoFit()|Out-Null
 foreach($i in (6..9)+(13..25)){
 function Total-Of($col){
 if($i -eq 9){return "SUM(tBlocks[$col])"}
 if($i -lt 9){return "SUMIFS(tBlocks[$col],tBlocks[QueueName],A$i)"}
 return "SUMIFS(tBlocks[$col],tBlocks[WorkDate],"+'">="&'+"A$i,tBlocks[WorkDate],"+'"<"&'+"A$i+7)"}
 $s.Range("B$i").Formula='='+(Total-Of Received)
 $s.Range("C$i").Formula='='+(Total-Of Eligible)
 $s.Range("D$i").Formula="=C$i-"+(Total-Of Met)
 $s.Range("E$i").Formula="=IF(C$i=0,"+'""'+",1-D$i/C$i)"
 $s.Range("F$i").Formula='='+(Total-Of RebuiltGap)+'/60'
 $s.Range("G$i").Formula='=IFERROR('+(Total-Of Lost)+'/'+(Total-Of Planned)+',"")'
 $s.Range("H$i").Formula='=IFERROR('+(Total-Of Worked)+'/'+(Total-Of PlanMinutes)+',"")'
 }
 $trial=$book.Sheets.Item('Trial')
 $trial.Range('A:A').ColumnWidth=24
 $trial.Range('B:H').ColumnWidth=17
 $trial.Range('B4').Validation.Add(1,1,1,'0','24')
 $trial.Range('B4').Validation.IgnoreBlank=$false
 foreach($i in 8..11){
    function Sum-Block($field,$queue){
        'SUMIFS(tBlocks['+$field+'],tBlocks[WorkDate],A'+$i+',tBlocks[QueueName],Review!$A$'+$queue+',tBlocks[Period],"AM")'
    }
    $trial.Range("B$i").Formula='='+(Sum-Block RebuiltGap 6)+'/60'
    $trial.Range("C$i").Formula='=MAX(0,('+(Sum-Block Worked 8)+'-'+(Sum-Block PlanMinutes 8)+')/60)'
    $trial.Range("D$i").Formula='='+(Sum-Block Eligible 6)
    $trial.Range("E$i").Formula='='+(Sum-Block Met 6)
    $trial.Range("F$i").Formula='=IF(D'+$i+'=0,"",E'+$i+'/D'+$i+')'
    $trial.Range("G$i").Formula='=IF(AND(ISNUMBER($B$4),$B$4>=0,$B$5=4,B'+$i+'>=$B$5,C'+$i+'>=$B$5+$B$4),$B$5,0)'
    $trial.Range("H$i").Formula="=B$i-G$i"
 }
 foreach($col in 'B','C','D','E','G','H'){$trial.Range($col+'12').Formula="=SUM($($col)8:$($col)11)"}
 $trial.Range('F12').Formula='=IF(D12=0,"",E12/D12)'
 $trial.Activate()
 $x.ActiveWindow.Zoom=85
 $x.ActiveWindow.DisplayGridlines=$false
 $s.Range('A28').Value2='   Use Trial to check which Monday delivery gaps a four-hour move from Returns could cover.'
 $s.Range('A29').Value2='   Protect reserve hours in Returns. Check both queues before authorizing a move.'
 $s.Range('A30').Value2='   Source: WorkforceOperations 1.1  /  Synthetic records  /  Toronto intake and UTC response times.'
 $p=Add-Page 'Workload'

 $cache=$book.PivotCaches().Create(1,'tBlocks')
 $pv=$cache.CreatePivotTable($p.Range('A3'),'QueueProfile')
 $pv.PivotFields('QueueName').Orientation=1
 $pv.PivotFields('Period').Orientation=1
 $pv.PivotFields('WeekNo').Orientation=3
 foreach($col in 'Received','Met','Shortage','Worked'){$df=$pv.AddDataField($pv.PivotFields($col),($col+' total'),-4157);$df.NumberFormat='#,##0'}
 $pv.TableStyle2='PivotStyleMedium9'
 $p.Range('A19').Value2='Shortage and worked time are in minutes. Use the week filter to inspect individual weeks.'
 $p.Range('A:E').ColumnWidth=23
 $a=Add-Page 'Audit'
 $a.Range('A1:C1').Merge()
 $a.Range('A1').Value2='Release 1.1   /   Reconciliation'
 $a.Range('A1:C1').Interior.Color=4861970
 $a.Range('A1:C1').Font.Color=16777215
 $a.Range('A1:C1').RowHeight=30
 $a.Columns.Item(1).ColumnWidth=42
 $a.Range('B:C').ColumnWidth=19
 $i=2
 foreach($test in @(
 @('Planner or time mismatch','=SUM(tBlocks[Mismatch])'),
 @('Planner rows vs 546','=ROWS(tPlanner[Minutes])-546'),
 @('Responses vs timestamp test','=SUMPRODUCT(ABS(tTickets[Met]-tTickets[VerifiedMet]))'),
 @('Tickets vs block count','=ROWS(tTickets[TicketID])-Review!B9'),
 @('Misses vs response test','=Review!D9-SUM(tTickets[Eligible])+SUM(tTickets[VerifiedMet])'),
 @('Hours vs SQL minutes','=Review!F9*60-SUM(tBlocks[Shortage])'),
 @('Total vs weekly requests','=Review!B9-SUM(Review!B13:B25)')
 )){
 $a.Range("A$i").Value2=$test[0];$a.Range("B$i").Formula=$test[1];$a.Range("C$i").Formula="=IF(B$i=0,"+'"PASS","CHECK")'
 $i++
 }
 $x.CalculateFull()
 foreach($i in 2..8){Write-Host $a.Range("A$i").Text $a.Range("B$i").Text;if($a.Range("C$i").Text -ne 'PASS'){throw 'Audit failed'}}
 $s.Activate()
 $x.ActiveWindow.Zoom=85
 $book.SaveAs((Join-Path $PWD 'excel/Operations.xlsx'),51)
}finally{if($book){$book.Close($false)};$x.Quit()}

# Strip the local path and editor identity that Office adds on save.
$archive=[IO.Compression.ZipFile]::Open((Resolve-Path 'excel/Operations.xlsx').Path,'Update')
try {
 foreach($entry in 'xl/workbook.xml','xl/pivotCache/pivotCacheDefinition1.xml','docProps/core.xml'){
    $item=$archive.GetEntry($entry)
    $reader=[IO.StreamReader]::new($item.Open())
    $xml=$reader.ReadToEnd()
    $reader.Dispose()
    $xml=$xml -replace '<mc:AlternateContent[^>]*><mc:Choice Requires="x15"><x15ac:absPath[^>]+/></mc:Choice></mc:AlternateContent>','' -replace 'refreshedBy="[^"]*"','refreshedBy="Operations"' -replace '<cp:lastModifiedBy>[^<]*</cp:lastModifiedBy>',''
    if($xml -match 'absPath|[A-Z]:\\Users\\'){throw "Unexpected path in $entry"}
    $stream=$item.Open()
    $stream.SetLength(0)
    $writer=[IO.StreamWriter]::new($stream,[Text.UTF8Encoding]::new($false))
    $writer.Write($xml)
    $writer.Dispose()
 }
} finally {$archive.Dispose()}

