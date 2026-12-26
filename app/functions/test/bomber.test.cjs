'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const E=require('../bomber_engine.cjs');
function match(){const s=E.create(42,'a');s.board=E.board(42,11,13);s.players.b=E.player();s.status='playing';s.startsAt=0;return s;}
const safe={a:{x:1.5,y:11.5},b:{x:9.5,y:1.5}};
test('four maps are symmetric and both spawns can escape',()=>{
  const maps=[];for(let id=0;id<4;id++){const b=E.board(42,11,13,id);maps.push(JSON.stringify([b.walls,b.crates]));
    for(const k of Object.keys(b.crates)){const [x,y]=k.split('_').map(Number);assert.equal(b.crates[E.key(10-x,12-y)],true);}
    for(const k of ['1_11','1_10','2_11','9_1','8_1','9_2'])assert.equal(b.crates[k]||b.walls[k],undefined);
  }assert.equal(new Set(maps).size,4);
});
test('cross stops at walls and the first crate',()=>{
  const s=match();s.board.walls={'5_3':true};s.board.crates={'3_5':true};
  const cells=E.blast(s,3,3,5);assert(cells.includes('3_5'));assert(!cells.includes('3_6'));assert(!cells.includes('5_3'));assert(!cells.includes('6_3'));
});
test('bomb retries do not duplicate and range/count are server-owned',()=>{
  const s=match();E.place(s,'a','one',safe,100);E.place(s,'a','one',safe,101);
  assert.equal(Object.keys(s.bombs).length,1);assert.equal(s.bombs.one.range,2);
  assert.throws(()=>E.place(s,'a','two',safe,101),/ocupada|bomba/);
});
test('chain explosions destroy crates and leave players outside fire alive',()=>{
  const s=match();s.board.walls={};s.board.crates={'4_3':true};
  s.bombs={one:{x:1,y:3,range:2,owner:'a',explodeAt:10},two:{x:3,y:3,range:3,owner:'b',explodeAt:9999}};
  E.advance(s,safe,10);assert.equal(Object.keys(s.bombs).length,0);assert.equal(Object.keys(s.events).length,2);
  assert.equal(s.board.crates['4_3'],undefined);assert(!s.events.two.cells.includes('5_3'));assert.equal(s.players.a.alive,true);
});
test('six powers apply once and stack only up to their caps',()=>{
  const s=match(),m={a:{x:1.5,y:11.5}};
  for(const type of ['yarn','tuna','fish','box','paw','cake'])for(let n=0;n<10;n++){
    s.powers['1_11']={type,x:1,y:11,availableAt:1};E.pickup(s,'a','1_11',m,100);
    assert.equal(s.powers['1_11'],undefined);
  }const p=s.players.a;assert.equal(p.range,5);assert.equal(p.maxBombs,3);assert.equal(p.speed,1.5);
  assert.equal(p.boxUntil,4100);assert.equal(p.paw,true);assert.equal(p.shieldUntil,5100);
});
test('walking into a lingering flame is lethal even when motion delivery is delayed',()=>{
  const s=match();s.events.one={cells:['1_11'],at:1000,until:1650};
  E.contact(s,'a',{x:1.5,y:11.5,at:1400},2500);assert.equal(s.players.a.alive,false);assert.equal(s.status,'settling');E.advance(s,{},3150);assert.equal(s.result.winner,'b');
  const untouched=match();untouched.events.one=s.events.one;E.contact(untouched,'a',{x:1.5,y:11.5,at:900},2500);assert.equal(untouched.players.a.alive,true);
});
test('shield absorbs a hit, grants recovery and clears only once',()=>{
  const s=match();s.players.a.shieldUntil=6000;s.events.one={cells:['1_11'],at:1000,until:2000};
  E.contact(s,'a',{x:1.5,y:11.5,at:1400},1400);assert.equal(s.players.a.alive,true);assert.equal(s.players.a.shieldUntil,0);
  assert.equal(s.players.a.immuneUntil,2200);assert.equal(s.players.a.boxUntil,3400);
  E.contact(s,'a',{x:1.5,y:11.5,at:1500},1500);assert.equal(s.players.a.alive,true);
});
test('simultaneous death and time expiry produce a draw',()=>{
  const s=match();s.events.one={cells:['1_11','9_1'],at:10,until:1000};E.advance(s,safe,100);assert.equal(s.result.winner,'draw');
  const timeout=match();E.advance(timeout,safe,E.config.match);assert.equal(timeout.result.winner,'draw');
});

test('match arenas preserve symmetry and open starting corridors',()=>{
 for(let map=0;map<4;map++) {
  const b=E.create(42,'a',map).board;
  assert.equal(b.columns,11);assert.equal(b.rows,13);
  for(const k of Object.keys(b.crates)){const [x,y]=k.split('_').map(Number);assert.equal(b.crates[E.key(10-x,12-y)],true);}
  for(const k of Object.keys(b.walls)){const [x,y]=k.split('_').map(Number);assert.equal(b.walls[E.key(10-x,12-y)],true);}
  for(const k of ['1_11','1_10','2_11','9_1','8_1','9_2'])assert.equal(b.crates[k]||b.walls[k],undefined);
 }
});
test('the lunar rooftop opens two mirrored rows, not one',()=>{
 const b=E.board(42,11,13,1),inner=y=>[2,4,6,8].filter(x=>b.walls[E.key(x,y)]).length;
 assert.deepEqual([2,4,6,8,10].map(inner),[4,0,4,0,4]);
});
test('one queue: the arena is drawn among the two chosen ones',()=>{
 const {arenaFor}=require('../bomber_server.cjs').internals;
 const s=E.create(42,'a',1),before=JSON.stringify(s.board);
 arenaFor(s,1,()=>1);assert.equal(JSON.stringify(s.board),before,'same choice, same arena');
 arenaFor(s,3,()=>0);assert.equal(s.board.mapId,1);
 arenaFor(s,3,()=>1);assert.equal(s.board.mapId,3);
 assert.deepEqual(s.board,E.board(42,11,13,3));
 arenaFor(s,undefined,()=>1);assert.equal(s.board.mapId,3);
});
test('delayed bomb uses tap cell rather than newer motion and rejects distant cells',()=>{
 const s=match();s.board.crates={};
 E.place(s,'a','tap',{a:{x:2.1,y:11.5}},100,'1_11');
 assert.equal(s.bombs.tap.x,1);assert.equal(s.bombs.tap.y,11);
 const other=match();other.board.crates={};
 assert.throws(()=>E.place(other,'a','far',safe,100,'7_11'),/posición/);
 assert.throws(()=>E.place(other,'a','outside',safe,100,'0_11'),/inválida/);
});

test('late detonation never extends fire or damages after the scheduled expiry',()=>{
 const s=match();s.board.walls={};s.board.crates={};
 s.bombs.one={x:1,y:11,range:2,owner:'a',explodeAt:1000};
 E.advance(s,safe,2000);
 assert.equal(s.events.one.at,1000);assert.equal(s.events.one.until,1650);
 assert.equal(s.players.a.alive,true);
});
test('fire expires exactly at its boundary and stale motion cannot cause a ghost hit',()=>{
 for(const [time,alive] of [[1649,false],[1650,true]]) {
  const s=match();s.events.one={cells:['1_11'],at:1000,until:1650};
  E.advance(s,{a:{x:1.5,y:11.5,at:time}},time);
  assert.equal(s.players.a.alive,alive);
 }
 const s=match();s.events.one={cells:['1_11'],at:1000,until:1650};
 E.advance(s,{a:{x:1.5,y:11.5,at:500}},1200);
 assert.equal(s.players.a.alive,true);
});
test('standing still or going silent is no protection from a blast',()=>{
 const blast={cells:['1_11'],at:1000,until:1650},at11={x:1.5,y:11.5,cell:'1_11'};
 for(const [m,alive] of [[{vx:0,vy:0,at:200},false],[{vx:2.6,vy:0,at:200},true],[{vx:0,vy:0,at:-600},true]]) {
  const s=match();s.events.one=blast;E.advance(s,{a:{...at11,...m}},1100);assert.equal(s.players.a.alive,alive,JSON.stringify(m));
 }
 // Reports paused for the whole flame: same tile before and after.
 const paused=match();paused.events.one=blast;
 E.contact(paused,'a',{...at11,vx:1,vy:0,at:1700},1750,true,{...at11,at:950});
 assert.equal(paused.players.a.alive,false);
 const moved=match();moved.events.one=blast;
 E.contact(moved,'a',{x:1.5,y:9.5,cell:'1_9',vx:0,vy:-1,at:1700},1750,true,{...at11,at:950});
 assert.equal(moved.players.a.alive,true);
});
test('late chain reaction shares the initiating bomb scheduled time',()=>{
 const s=match();s.board.walls={};s.board.crates={};
 s.bombs={one:{x:3,y:3,range:2,owner:'a',explodeAt:1000},two:{x:4,y:3,range:2,owner:'b',explodeAt:3000}};
 E.advance(s,safe,2000);
 assert.equal(s.events.two.at,1000);assert.equal(s.events.two.until,1650);
});

test('separately delivered simultaneous deaths settle to a draw in either order',()=>{
 for(const order of [['a','b'],['b','a']]) {
  const s=match();s.events.one={cells:['1_11','9_1'],at:1000,until:1650};
  E.contact(s,order[0],{...safe[order[0]],at:1400},2000);
  assert.equal(s.status,'settling');assert.equal(s.result,undefined);
  E.contact(s,order[1],{...safe[order[1]],at:1410},2200);
  assert.equal(s.result.winner,'draw');
  E.advance(s,{},3000);assert.equal(s.result.winner,'draw');
 }
});
test('settlement checks both latest motions and rejects late or expired flame contacts',()=>{
 const s=match();s.events.one={cells:['1_11','9_1'],at:1000,until:1650};
 E.contact(s,'a',{...safe.a,at:1400},2000);
 E.advance(s,{b:{...safe.b,at:1410}},2650);assert.equal(s.result.winner,'draw');
 const winner=match();winner.events.one=s.events.one;
 E.contact(winner,'a',{...safe.a,at:1400},2000);
 E.contact(winner,'b',{...safe.b,at:1650},2200);
 E.advance(winner,{},2650);assert.equal(winner.result.winner,'b');
});
test('a bomb that explodes late still counts who reported inside its flame',()=>{
 const inFlame={x:1.5,y:11.5,cell:'1_11',vx:.01,vy:0};
 // The server woke up 1.2 s late: the flame is over, but this report was in it.
 const s=match();s.bombs.one={owner:'b',x:1,y:11,range:2,createdAt:-1800,explodeAt:1000};
 E.advance(s,{a:{...inFlame,at:1300}},2200);assert.equal(s.players.a.alive,false);
 // A report from before the blast proves nothing: the cat may have left.
 const left=match();left.bombs.one={owner:'b',x:1,y:11,range:2,createdAt:-1800,explodeAt:1000};
 E.advance(left,{a:{...inFlame,at:900}},2200);assert.equal(left.players.a.alive,true);
 // The next report from the same tile does, even if the previous was in the flame.
 const next=match();next.events={one:{cells:['1_11'],at:1000,until:1650,owner:'b'}};
 E.contact(next,'a',{...inFlame,at:2100},2200,true,{...inFlame,at:1300});assert.equal(next.players.a.alive,false);
 // Pretending to walk while standing still is no way out either.
 const fake=match();fake.events={one:{cells:['1_11'],at:1000,until:1650,owner:'b'}};
 E.contact(fake,'a',{...inFlame,at:1700},1750,true,{...inFlame,at:950});assert.equal(fake.players.a.alive,false);
});
test('only a step on a burning tile needs the whole match',()=>{
 const {touches}=require('../bomber_server.cjs').internals,flames=[{cells:['1_11'],at:1000,until:1650}];
 assert.equal(touches(flames,{cell:'1_11',at:1200}),true);
 assert.equal(touches(flames,{cell:'5_5',at:1200}),false);
 assert.equal(touches(flames,{cell:'1_11',at:1700},{cell:'1_11',at:900}),true);
 assert.equal(touches(flames,{cell:'1_11',at:2600},{cell:'1_11',at:1700}),false);
});
test('a match only carries the four clothing slots',()=>{
 const {clothes}=require('../bomber_server.cjs').internals;
 assert.deepEqual(clothes({head:'explorer',neck:null,eyes:'x'.repeat(5000),body:{a:1},extra:'y'}),{head:'explorer'});
 assert.deepEqual(clothes(null),{});
});

test('sudden death: mirrored batches, a free middle and the same plan as the app',()=>{
  for(let map=0;map<4;map++) {
    const plan=E.closing(11,13,map),at=Object.fromEntries(plan),start=E.config.match-E.config.suddenDeath;
    const batches={};
    for(const [k,ms] of plan) {
      const [x,y]=k.split('_').map(Number);assert.equal(at[E.key(10-x,12-y)],ms);
      assert(ms>=start+1500&&ms<E.config.match);assert.equal((ms-start-1500)%2500,0);(batches[ms]||=[]).push(k);
    }
    assert.equal(Object.keys(batches).length,16);
    for(const b of Object.values(batches)) assert(b.length>=2&&b.length<=6,`${b.length}`);
    assert.equal(at['5_7'],undefined);
  }
  // The same samples are in test/bomber_sudden_test.dart.
  assert.deepEqual([0,1,2,3].map(m=>{const p=E.closing(11,13,m);return [p.length,p[0][0],p[1][0],p.at(-1)[0],p.at(-1)[1]];}),[[70,'1_1','9_11','3_4',174000],[74,'1_1','9_11','3_4',174000],[70,'1_1','9_11','3_4',174000],[74,'1_1','9_11','3_4',174000]]);
});
const duel=()=>{const s=match();s.suddenDeath=true;s.board.crates={};return s;};
test('sudden death: walls take what they cover and the last cat standing wins',()=>{
  const s=duel(),[k,ms]=E.closing(11,13,0)[0],[x,y]=k.split('_').map(Number);
  s.board.crates[k]=true;s.powers[k]={type:'yarn',x,y,availableAt:0};
  const m={a:{x:x+.5,y:y+.5,at:ms-90,vx:2.6,vy:0},b:{x:5.5,y:7.5,at:ms,vx:0,vy:0}};
  E.advance(s,m,ms-1);assert.equal(s.board.walls[k],undefined);
  // A moving cat may already be out: its last report is from before the wall.
  E.advance(s,m,ms+10);assert.equal(s.board.walls[k],true);assert.equal(s.board.crates[k],undefined);assert.equal(s.powers[k],undefined);
  assert.equal(s.players.a.alive,true);
  E.advance(s,m,ms+600);assert.equal(s.players.a.alive,false);assert.equal(s.status,'settling');
  E.advance(s,{b:m.b},ms+1400);assert.equal(s.result.winner,'b');
});
test('sudden death: both cats under a wall draw, and old matches never close',()=>{
  const s=duel(),[[k,ms],[other]]=E.closing(11,13,0),spot=q=>{const [x,y]=q.split('_').map(Number);return {x:x+.5,y:y+.5,at:ms+50,vx:0,vy:0};};
  E.advance(s,{a:spot(k),b:spot(other)},ms+60);assert.equal(s.result.winner,'draw');
  const old=match();delete old.suddenDeath;old.board.crates={};const walls=Object.keys(old.board.walls).length;
  E.advance(old,safe,E.config.match-1);assert.equal(Object.keys(old.board.walls).length,walls);
});
