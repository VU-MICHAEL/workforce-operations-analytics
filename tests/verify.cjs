// Offline reconciliation. Run with Node.js 20+ from any working directory.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const assert = require('node:assert/strict');
const root = path.join(__dirname, '..');
const read = file => fs.readFileSync(path.join(root, file), 'utf8');

// Export-Csv emits one quoted record per line for this dataset.
function csv(name) {
  const lines = read('data/' + name + '.csv').trim().split(/\r?\n/);
  const parse = line => line.slice(1, -1).split('","').map(x => x.replaceAll('""', '"'));
  const headers = parse(lines.shift());
  return lines.map(line => {
    const cells = parse(line);
    assert.equal(cells.length, headers.length, name);
    return Object.fromEntries(headers.map((h, i) => [h, cells[i]]));
  });
}

const key = (date, queue, period) => [date.slice(0, 10), queue, period].join('/');
const queues = new Map(csv('Queues').map(q => [q.QueueID, q.QueueName]));
const periods = new Map(csv('Periods').map(p => [p.BlockID, p.Period]));
const fromFact = row => key(row.WorkDate, queues.get(row.QueueID), periods.get(row.BlockID));
const grid = new Map();
for (let week = 1; week <= 13; week++) {
  for (const row of csv('planner/week-' + week)) {
    for (const period of ['AM', 'PM']) {
      const id = key(row.WorkDate, row.QueueName, period);
      assert(!grid.has(id), 'Duplicate planner block ' + id);
      grid.set(id, {WeekNo:week, Required:+row[period], Planned:0, Worked:0,
        Lost:0, OtherLost:0, Received:0, Eligible:0, Met:0});
    }
  }
}
assert.equal(grid.size, 546);

const assignments = csv('Assignments');
const shifts = new Set();
for (const s of csv('Shifts')) {
  const id = [s.AgentID, s.WorkDate, s.BlockID].join('/');
  assert(!shifts.has(id), 'Duplicate shift ' + id);
  shifts.add(id);
  const team = assignments.filter(a => a.AgentID === s.AgentID &&
    a.ValidFrom <= s.WorkDate && (!a.ValidTo || a.ValidTo > s.WorkDate));
  assert.equal(team.length, 1, id);
  assert.equal(team[0].QueueID, s.QueueID, id);
  const b = grid.get(fromFact(s));
  assert.equal(+s.ScheduledMinutes, +s.WorkedMinutes + +s.UnplannedMinutes + +s.OtherLostMinutes, id);
  b.Planned += +s.ScheduledMinutes;
  b.Worked += +s.WorkedMinutes;
  b.Lost += +s.UnplannedMinutes;
  b.OtherLost += +s.OtherLostMinutes;
}
assert.equal(shifts.size, 4680);

const cutoff = Date.parse('2026-04-06T04:00:00Z');
const toronto = new Intl.DateTimeFormat('sv-SE', {
  timeZone:'America/Toronto', year:'numeric', month:'2-digit', day:'2-digit',
  hour:'2-digit', hourCycle:'h23'
});
const tickets = new Set();
for (const t of csv('Tickets')) {
  assert(!tickets.has(t.TicketID), 'Duplicate request ' + t.TicketID);
  tickets.add(t.TicketID);
  const start = Date.parse(t.OpenedUTC + 'Z');
  const end = t.FirstHumanResponseUTC ? Date.parse(t.FirstHumanResponseUTC + 'Z') : Infinity;
  assert(start < cutoff && end >= start, t.TicketID);
  const local = Object.fromEntries(toronto.formatToParts(start).map(p => [p.type, p.value]));
  assert(+local.hour >= 8 && +local.hour < 16, t.TicketID);
  assert.equal(t.WorkDate.slice(0,10), [local.year, local.month, local.day].join('-'));
  assert.equal(t.BlockID, +local.hour < 12 ? '1' : '2');
  const due = start + 120 * 60000;
  const eligible = Number(due <= cutoff);
  const met = Number(eligible && end <= due);
  assert.equal(+t.Eligible, eligible);
  assert.equal(+t.Met, met);
  const b = grid.get(fromFact(t));
  b.Received++;
  b.Eligible += eligible;
  b.Met += met;
}
assert.equal(tickets.size, 24001);

const rows = csv('Blocks');
const seen = new Set();
for (const r of rows) {
  const id = key(r.WorkDate, r.QueueName, r.Period);
  assert(!seen.has(id), id);
  seen.add(id);
  const b = grid.get(id);
  b.Shortage = Math.max(b.Required - b.Worked, 0);
  b.Flag = Number(b.Shortage > 0 && b.Eligible >= 20 && b.Met / b.Eligible < 0.9);
  for (const [metric,value] of Object.entries(b)) assert.equal(+r[metric],value,id + ' ' + metric);
}
assert.equal(seen.size, grid.size);
const sum = (group, metric) => group.reduce((n,r) => n + +r[metric],0);
assert.deepEqual(['Received','Eligible','Met','Shortage'].map(m => sum(rows,m)),[24001,24001,21851,14160]);

// Recompute rolling candidates independently of the SQL window function.
const ranked = [];
for (let week = 4; week <= 13; week++) {
  const groups = new Map();
  for (const r of rows.filter(r => +r.WeekNo <= week && +r.WeekNo > week-4)) {
    const id = [r.QueueName,r.WeekdayLabel,r.Period].join('/');
    if (!groups.has(id)) groups.set(id,[]);
    groups.get(id).push(r);
  }
  const candidates = [];
  for (const [id,group] of groups) {
    assert.equal(group.length,4);
    const flags = sum(group,'Flag');
    if (flags >= 2) candidates.push({id,flags,gap:sum(group,'Shortage'),misses:sum(group,'Eligible')-sum(group,'Met')});
  }
  candidates.sort((a,b) => b.gap-a.gap || b.misses-a.misses || a.id.localeCompare(b.id));
  candidates.forEach((c,i) => ranked.push([week,c.id,c.flags,c.gap,c.misses,i+1]));
}
assert.deepEqual(ranked,csv('Priority').map(r => [+r.WeekNo,[r.QueueName,r.WeekdayLabel,r.Period].join('/'),
  +r.Flags,+r.Gap,+r.Misses,+r.PriorityRank]));

const mondays = rows.filter(r => +r.WeekNo>=10 && r.WeekdayLabel==='1 Mon' && r.Period==='AM' && r.QueueName==='Delivery issues');
assert.deepEqual(['Eligible','Met','Shortage'].map(m => sum(mondays,m)),[311,199,1380]);
for (const [reserve,expected] of [[0,16],[2,12],[4,4],[10,0]]) {
  const feasible = mondays.filter(r => {
    const donor = grid.get(key(r.WorkDate,'Returns','AM'));
    return +r.Shortage>=240 && donor.Worked-donor.Required>=240+reserve*60;
  });
  assert.equal(feasible.length * 4, expected);
}

// Compare the five embedded Power Query snapshots with the ordered exports.
const model = JSON.parse(read('powerbi/Workforce.SemanticModel/model.bim')).model;
assert.equal(model.tables.length,5);
for (const table of model.tables) {
  const expression = table.partitions[0].source.expression.join('\n');
  const encoded = expression.match(/Binary\.FromText\("([^"]+)"/)[1];
  const actual = JSON.parse(zlib.inflateRawSync(Buffer.from(encoded,'base64')));
  const expected = csv(table.name).map(r => table.columns.map(c => r[c.name] || null));
  assert.equal(actual.length,expected.length);
  actual.forEach((row,i) => assert.deepEqual(row,expected[i],table.name+' row '+(i+1)));
}
console.log('PASS | 4,680 shifts | 24,001 tickets | 546 blocks | '+ranked.length+' ranked rows | 4 trial settings | 5 Power BI tables');
