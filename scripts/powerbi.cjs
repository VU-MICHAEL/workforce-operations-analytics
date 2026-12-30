const fs=require('fs'),z=require('zlib'),assert=require('assert');
const save=(file,o)=>{fs.mkdirSync(require('path').dirname(file),{recursive:true});fs.writeFileSync(file,typeof o==='string'?o:JSON.stringify(o,null,2))};
const read=k=>fs.readFileSync('data/'+k+'.csv','utf8').trim().split(/\r?\n/).map(l=>l.slice(1,-1).split('","'));
const root='powerbi/Workforce',m=root+'.SemanticModel/',r=root+'.Report/',def=r+'definition/';
const schema=(type,v)=>'https://developer.microsoft.com/json-schemas/fabric/item/'+type+'/'+v+'/schema.json';
save(root+'.pbip',{$schema:'https://developer.microsoft.com/json-schemas/fabric/pbip/pbipProperties/1.0.0/schema.json',version:'1.0',artifacts:[{report:{path:'Workforce.Report'}}],settings:{enableAutoRecovery:true}});
save(m+'definition.pbism',{$schema:schema('semanticModel/definitionProperties','1.0.0'),version:'1.0',settings:{}});
save(r+'definition.pbir',{$schema:schema('report/definitionProperties','2.0.0'),version:'4.0',datasetReference:{byPath:{path:'../Workforce.SemanticModel'}}});
const tables=[],relationships=[];
for(const name of ['Calendar','Queues','Periods','Coverage','Tickets']){
 const [headers,...data]=read(name);
 const columns=headers.map(h=>({name:h,sourceColumn:h,dataType:/Date|UTC/.test(h)?'dateTime':/Label|Name|Code|Period/.test(h)?'string':'int64',summarizeBy:'none',...(/Date/.test(h)?{formatString:'dd MMM yyyy'}:{})}));
 const base=z.deflateRawSync(JSON.stringify(data.map(row=>row.map(v=>v===''?null:v)))).toString('base64');
 const types=columns.map(c=>'{"'+c.name+'", '+({dateTime:'type datetime',int64:'Int64.Type',string:'type text'}[c.dataType])+'}').join(', ');
 const expression=['let','    Rows = Json.Document(Binary.Decompress(Binary.FromText("'+base+'", BinaryEncoding.Base64), Compression.Deflate)),','    Source = Table.FromRows(Rows, '+JSON.stringify(headers).replace('[','{').replace(']','}')+'),','    Typed = Table.TransformColumnTypes(Source, {'+types+'}, "en-CA")','in','    Typed'];
 tables.push({name,columns,partitions:[{name,mode:'import',source:{type:'m',expression}}]});
 if(['Tickets','Coverage'].includes(name))for(const [k,t] of Object.entries({WorkDate:'Calendar',BlockID:'Periods',QueueID:'Queues'}))relationships.push({name:name+'_'+k,fromTable:name,fromColumn:k,toTable:t,toColumn:k});
}
const metrics={
 'Requests':'COUNTROWS(Tickets) + 0','Eligible requests':'SUM(Tickets[Eligible]) + 0','On time':'SUM(Tickets[Met]) + 0','Misses':'[Eligible requests] - [On time]','Service rate':'DIVIDE([On time],[Eligible requests])','Short hours':'DIVIDE(SUM(Coverage[Shortage]),60)','Coverage rate':'DIVIDE(SUM(Coverage[Worked]),SUM(Coverage[Required]))','Absence rate':'DIVIDE(SUM(Coverage[Lost]),SUM(Coverage[Planned]))','Worked hours':'SUM(Coverage[Worked])/60','Required hours':'SUM(Coverage[Required])/60','Scheduled hours':'SUM(Coverage[Planned])/60',
 'Flagged blocks':'SUMX(CROSSJOIN(VALUES(\'Calendar\'[WorkDate]),VALUES(Queues[QueueID]),VALUES(Periods[BlockID])),IF([Eligible requests]>=20 && [Service rate]<0.9 && [Short hours]>0,1,0))',
 'Four week flags':"VAR w = MAX('Calendar'[WeekNo]) RETURN IF(w>=4,CALCULATE([Flagged blocks],REMOVEFILTERS('Calendar'[WorkDate]),FILTER(ALL('Calendar'[WeekNo]),'Calendar'[WeekNo]>w-4 && 'Calendar'[WeekNo]<=w)))"
};
tables[3].measures=Object.entries(metrics).map(([name,expression])=>({name,expression,formatString:name.endsWith('rate')?'0.0%':name.endsWith('hours')?'#,0.0':'#,0'}));
save(m+'model.bim',{name:'Workforce',compatibilityLevel:1567,model:{culture:'en-US',defaultPowerBIDataSourceVersion:'powerBI_V3',sourceQueryCulture:'en-US',tables,relationships}});
save('powerbi/Measures.dax',Object.entries(metrics).map(([n,e])=>n+' = '+e).join('\n\n'));
const report=(t,v='1.0.0')=>schema('report/definition/'+t,v);
save(def+'report.json',{$schema:report('report','2.0.0'),themeCollection:{baseTheme:{name:'CY24SU10',reportVersionAtImport:'5.59',type:'SharedResources'}}});
save(def+'version.json',{$schema:report('versionMetadata'),version:'2.0.0'});
const pages=['a0000000000000000001','a0000000000000000002'];
save(def+'pages/pages.json',{$schema:report('pagesMetadata'),pageOrder:pages,activePageName:pages[0]});
const lit=v=>({expr:{Literal:{Value:"'"+v+"'"}}});
for(let i=0;i<2;i++){
 const path=def+'pages/'+pages[i]+'/';
 save(path+'page.json',{$schema:report('page','1.4.0'),name:pages[i],displayName:i?'02   Coverage & exceptions':'01   Service performance',displayOption:'FitToPage',height:800,width:1320});
 let seq=0;
 function visual(visualType,title,x,y,width,height,fields){
 const name='b'+i+(++seq+'').padStart(18,'0'),queryState={};
 for(const [role,items] of Object.entries(fields))queryState[role]={projections:items.map(item=>{
 const [Entity,Property]=item.includes('.')?item.split('.'):['Coverage',item],kind=item.includes('.')?'Column':'Measure';
 return {field:{[kind]:{Expression:{SourceRef:{Entity}},Property}},queryRef:Entity+'.'+Property,nativeQueryRef:Property,...(kind==='Column'||visualType==='tableEx'?{active:true}:{})}
 })};
 const visual={visualType,query:{queryState},visualContainerObjects:{title:[{properties:{show:{expr:{Literal:{Value:'true'}}},text:lit(title),fontColor:{solid:{color:lit('#134559')}},fontSize:{expr:{Literal:{Value:'13D'}}}}}]},drillFilterOtherVisuals:true};
 const off={expr:{Literal:{Value:'false'}}};
 if(visualType==='card')visual.objects={categoryLabels:[{properties:{show:off}}],labels:[{properties:{labelDisplayUnits:{expr:{Literal:{Value:'1D'}}},fontSize:{expr:{Literal:{Value:'30D'}}},color:{solid:{color:lit('#126D69')}}}}]};
 if(visualType==='slicer')visual.objects={data:[{properties:{mode:lit('Dropdown')}}],header:[{properties:{show:off}}]};
 if(visualType==='clusteredBarChart'||visualType==='lineChart')visual.objects={categoryAxis:[{properties:{showAxisTitle:off}}],valueAxis:[{properties:{showAxisTitle:off}}],dataPoint:[{properties:{defaultColor:{solid:{color:lit('#127A78')}}}}]};
 if(i && visualType==='lineChart')delete visual.objects.dataPoint;
 if(visualType==='tableEx')visual.objects={grid:[{properties:{textSize:{expr:{Literal:{Value:'12D'}}}}}]};
 save(path+'visuals/'+name+'/visual.json',{$schema:report('visualContainer','2.1.0'),name,position:{x,y,width,height,z:seq*1000,tabOrder:seq*1000},visual})
 }
 const queue='Queues.QueueName',period='Periods.Period',week='Calendar.WeekNo',day='Calendar.WeekdayLabel';
 [queue,week,period].forEach((v,j)=>visual('slicer',['KITCHENER    /    Queue','Week    /    01–13','Intake    /    Toronto'][j],18+j*430,6,420,100,{Values:[v]}));
 (i?['Required hours','Worked hours','Coverage rate','Absence rate']:['Requests','Service rate','Misses','Short hours']).forEach((n,j)=>visual('card',n,18+j*323,115,310,112,{Values:[n]}));
 visual('clusteredBarChart',i?'Uncovered hours by weekday':'First reply within two hours   /   target 90%',18,240,592,252,{Category:[i?day:queue],Y:[i?'Short hours':'Service rate']});
 visual('lineChart',i?'Staffing hours per week':'Late or unanswered requests per week',628,240,665,252,{Category:[week],Y:i?['Worked hours','Required hours']:['Misses']});
 visual('tableEx',i?'Block detail   /   Four week flags end at the latest selected week. Review counts of 2 or more.':'Weekly review   /   Synthetic intake from 5 Jan to 5 Apr 2026',18,508,1275,275,{Values:i?[queue,day,period,'Required hours','Worked hours','Short hours','Service rate','Four week flags']:[week,queue,'Requests','Eligible requests','On time','Misses','Service rate','Short hours','Flagged blocks']});
}
