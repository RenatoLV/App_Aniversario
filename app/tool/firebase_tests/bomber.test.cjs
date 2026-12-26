// Run only against the Firebase emulators; all players are disposable fixtures.
'use strict';
const assert=require('node:assert/strict');
const project='demo-cumplemes',dbHost=process.env.FIREBASE_DATABASE_EMULATOR_HOST;
if(!dbHost||!process.env.FIREBASE_AUTH_EMULATOR_HOST||!process.env.FIRESTORE_EMULATOR_HOST)throw Error('Use firebase emulators:exec');
const endpoint=`http://127.0.0.1:5001/${project}/us-central1/bomberMatch`;
async function user(){const r=await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({returnSecureToken:true})});const d=await r.json();assert(r.ok);return {id:d.localId,token:d.idToken};}
async function api(u,action,extra={},allowed=true){const r=await fetch(endpoint,{method:'POST',headers:{'Content-Type':'application/json',...(u?{Authorization:`Bearer ${u.token}`}:{})},body:JSON.stringify({action,...extra})});const d=await r.json();assert.equal(r.ok,allowed,JSON.stringify(d));return d;}
async function rt(u,path,method='GET',data,allowed=true){const admin=u==='admin';const r=await fetch(`http://${dbHost}/${path}.json?ns=${project}-default-rtdb${!admin&&u?'&auth='+u.token:''}`,{method,headers:{'Content-Type':'application/json',...(admin?{Authorization:'Bearer owner'}:{})},...(data===undefined?{}:{body:JSON.stringify(data)})});const text=await r.text();assert.equal(r.ok,allowed,`${method} ${path}: ${r.status} ${text}`);return r.ok?JSON.parse(text):null;}
async function seed(path,fields){const r=await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/projects/${project}/databases/(default)/documents/${path}`,{method:'PATCH',headers:{Authorization:'Bearer owner','Content-Type':'application/json'},body:JSON.stringify({fields:Object.fromEntries(Object.entries(fields).map(([k,v])=>[k,{stringValue:v}]))})});assert(r.ok,await r.text());}
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function main(){
  const a=await user(),b=await user(),c=await user();
  for(const [i,u] of [a,b,c].entries()){await seed('players/'+u.id,{nickname:'Test '+i});await seed('user_directory/'+u.id,{name:'Test '+i,nameKey:'test'+i});}
  await seed(`players/${a.id}/progress/current`,{payload:JSON.stringify({'rincon.v1':JSON.stringify({catCare:{maru:{outfit:{head:'explorer'}}}})})});
  await api(null,'find',{},false);await api(a,'find',{mapId:99},false);
  const first=await api(a,'find',{mapId:1,cat:'maru'}),second=await api(b,'find',{mapId:1,cat:'nube'});
  assert.equal(first.room,second.room,'matching same arena should join the waiting room');
  const root=`bomberRooms/${first.room}`;
  let room=await rt(a,root);assert.equal(room.state.status,'ready');assert.equal(room.members[a.id].outfit.head,'explorer');assert.equal(room.members[b.id].cat,'nube');
  await rt(c,root,'GET',undefined,false);await rt(null,root,'GET',undefined,false);
  await rt(a,root+'/state/players/'+a.id+'/range','PUT',99,false);
  await rt(a,root+'/state/bombs/forged','PUT',{range:999},false);
  await rt(a,root+'/motion/'+b.id,'PUT',room.motion[b.id],false);
  await rt(a,root+'/motion/'+a.id,'DELETE',undefined,false);
  await rt(a,root+'/presence/'+a.id,'DELETE',undefined,false);
  await api(c,'ready',{room:first.room},false);
  await api(a,'ready',{room:first.room});await api(b,'ready',{room:first.room});
  const m={...room.motion[a.id],x:1.6,vx:1,at:{'.sv':'timestamp'}};
  await rt(a,root+'/motion/'+a.id,'PUT',m,false); // countdown cannot be bypassed
  // Advance the disposable fixture's server countdown, not wall-clock sleeps.
  await rt('admin',root+'/state/startsAt','PUT',Date.now()-1000);
  await sleep(120);await rt(a,root+'/motion/'+a.id,'PUT',m);
  await rt(a,root+'/motion/'+a.id,'PUT',{...m,x:9.5,y:1.5,gx:9,gy:1,cell:'9_1'},false);
  await rt(a,root+'/motion/'+a.id,'PUT',{...m,x:2.5,y:10.5,gx:2,gy:10,cell:'2_10'},false);
  // Waiting a full second must not buy a jump over a wall, a crate or 3 tiles.
  const spot=(x,y)=>({x,y,gx:Math.floor(x),gy:Math.floor(y),cell:`${Math.floor(x)}_${Math.floor(y)}`,vx:0,vy:0,at:{'.sv':'timestamp'}});
  const mine=root+'/motion/'+a.id,arena=(await rt(a,root)).state.board;
  await rt('admin',root+'/state/board/crates','PUT',{'2_11':true,'9_9':true});
  await sleep(1050);
  await rt(a,mine,'PUT',spot(3.2,11.5),false); // the crate at 2_11 is between
  await rt(a,mine,'PUT',spot(1.5,8.4),false); // three tiles
  await rt('admin',root+'/state/players/'+a.id+'/stunUntil','PUT',Date.now()+60000);
  await rt(a,mine,'PUT',spot(1.5,10.4),false); // stunned
  await rt('admin',root+'/state/players/'+a.id+'/stunUntil','PUT',0);
  await rt(a,mine,'PUT',spot(1.5,9.4)); // two free tiles after a stall
  await sleep(1050);await rt(a,mine,'PUT',spot(1.5,11.4));
  await rt('admin',root+'/state/board/crates','PUT',arena.crates);
  // A pickup says whether it counted, so the phone can give the power back.
  await rt('admin',root+'/state/powers','PUT',{'1_11':{type:'box',x:1,y:11,availableAt:1},'9_9':{type:'yarn',x:9,y:9,availableAt:1}});
  assert.equal((await api(a,'pickup',{room:first.room,cell:'9_9'})).picked,false,'too far');
  assert.equal((await api(a,'pickup',{room:first.room,cell:'1_11'})).picked,true);
  assert.equal((await api(a,'pickup',{room:first.room,cell:'1_11'})).picked,false,'already taken');
  await rt('admin',root+'/state/powers','DELETE');
  await api(a,'bomb',{room:first.room,id:'f'.repeat(32)});
  room=await rt(a,root);assert.equal(room.state.bombs['f'.repeat(32)].range,2);
  const plannedExplosion=room.state.bombs['f'.repeat(32)].explodeAt;
  await api(a,'bomb',{room:first.room,id:'f'.repeat(32)});
  assert.equal(Object.keys((await rt(a,root)).state.bombs).length,1);
  await sleep(3200);
  room=await rt(a,root);
  // Emulator cold starts can deliver the database event after the fuse expires.
  // Poll the result without calling sync, preserving the authoritative-trigger check.
  for(let n=0;n<60&&room.state.bombs?.['f'.repeat(32)];n++) {
    await sleep(100);room=await rt(a,root);
  }
  assert.equal(room.state.bombs?.['f'.repeat(32)],undefined,'database trigger detonates without a client sync');
  assert(room.state.events?.['f'.repeat(32)],'server creates the flame');
  const detonation=room.state.events['f'.repeat(32)];
  assert.equal(detonation.until-detonation.at,650,'damage has a fixed duration even after delayed delivery');
  assert.equal(detonation.at,room.state.bombs?.['f'.repeat(32)]?.explodeAt??plannedExplosion,'detonation respects the fuse');
  // Exit, then check invitations in a different arena and with another cat.
  await api(a,'leave',{room:first.room});room=await rt(b,root);assert.equal(room.state.result.winner,b.id);
  const invite=await api(a,'invite',{target:b.id,mapId:3,cat:'milo'});
  const inbox=await rt(b,'bomberInvites/'+b.id);assert.equal(inbox[invite.room].mapId,3);
  await api(c,'accept',{room:invite.room,cat:'lady'},false);
  await rt(c,'bomberInvites/'+b.id,'GET',undefined,false);
  await api(b,'accept',{room:invite.room,cat:'lady'});
  room=await rt(b,'bomberRooms/'+invite.room);assert.equal(room.state.status,'ready');assert.equal(room.members[a.id].cat,'milo');assert.equal(room.state.board.mapId,3);
  const contactRoot='bomberRooms/'+invite.room;
  await rt('admin',contactRoot+'/state/status','PUT','playing');
  await rt('admin',contactRoot+'/state/startsAt','PUT',Date.now()-1000);
  const flameTime=Date.now();
  await rt('admin',contactRoot+'/state/events/contact','PUT',{cells:[room.motion[a.id].cell],at:flameTime,until:flameTime+650});
  await rt(a,contactRoot+'/motion/'+a.id,'PUT',{...room.motion[a.id],x:1.6,at:{'.sv':'timestamp'}});
  for(let n=0;n<20;n++){room=await rt(a,contactRoot);if(room.state.result)break;await sleep(100);}
  assert.equal(room.state.result?.winner,b.id,'motion trigger catches contact with an existing flame');
  await api(b,'leave',{room:invite.room});await api(a,'leave',{room:invite.room});
  const duelA=await api(a,'find',{mapId:2}),duelB=await api(b,'find',{mapId:2});
  assert.equal(duelA.room,duelB.room);
  const duelRoot='bomberRooms/'+duelA.room;
  await api(a,'ready',{room:duelA.room});await api(b,'ready',{room:duelA.room});
  await rt('admin',duelRoot+'/state/startsAt','PUT',Date.now()-1000);
  room=await rt(a,duelRoot);
  const simultaneousAt=Date.now();
  await rt('admin',duelRoot+'/state/events/tie','PUT',{cells:[room.motion[a.id].cell,room.motion[b.id].cell],at:simultaneousAt,until:simultaneousAt+650});
  await Promise.all([a,b].map(u=>rt(u,duelRoot+'/motion/'+u.id,'PUT',{...room.motion[u.id],at:{'.sv':'timestamp'}})));
  await api(a,'sync',{room:duelA.room});
  for(let n=0;n<60;n++){room=await rt(a,duelRoot);if(room.state.result)break;await sleep(100);}
  assert.equal(room.state.result?.winner,'draw','two timestamped flame contacts resolve together');
  await api(a,'leave',{room:duelA.room});await api(b,'leave',{room:duelA.room});
  const restarted=await api(a,'find',{mapId:2});
  assert.notEqual(restarted.room,duelA.room,'a restart cannot reuse the completed arena');
  await api(a,'leave',{room:restarted.room});
  const restartedAgain=await api(a,'find',{mapId:2});
  assert.notEqual(restartedAgain.room,restarted.room,'leaving a waiting arena completes before restarting');
  await api(a,'leave',{room:restartedAgain.room});
  const declined=await api(a,'invite',{target:c.id,mapId:2,cat:'lady'});
  await api(c,'decline',{room:declined.room});assert.equal(await rt(c,'bomberInvites/'+c.id+'/'+declined.room),null);
  room=await rt(a,'bomberRooms/'+declined.room);assert.equal(room.state.status,'abandoned','a refusal closes the room at once');assert.equal(room.state.declined,true);
  // One queue: different arenas meet, in one of the two chosen.
  const roof=await api(a,'find',{mapId:1}),temple=await api(c,'find',{mapId:3});assert.equal(roof.room,temple.room);
  room=await rt(a,'bomberRooms/'+roof.room);assert([1,3].includes(room.state.board.mapId));assert.equal(room.state.status,'ready');
  await api(a,'rematch',{room:roof.room});await api(b,'rematch',{room:roof.room},false);
  await api(a,'leave',{room:roof.room});await api(c,'leave',{room:roof.room});
  // A rematch: first the request, then the answer, in the same arena.
  const again=await api(a,'rematch',{room:roof.room,cat:'maru'});assert.notEqual(again.room,roof.room);
  assert.equal((await rt(c,'bomberRooms/'+roof.room+'/rematch')).uid,a.id);
  assert((await rt(c,'bomberInvites/'+c.id))[again.room]);
  const yes=await api(c,'rematch',{room:roof.room,cat:'lady'});assert.equal(yes.room,again.room);
  assert.equal((await rt(a,'bomberRooms/'+again.room)).state.board.mapId,room.state.board.mapId);
  assert.equal(await rt(c,'bomberInvites/'+c.id+'/'+again.room),null);
  await api(a,'leave',{room:again.room});await api(c,'leave',{room:again.room});
  // Cancelling an offer takes it back: the rival opens a new one instead of waiting in an empty room.
  const lonely=await api(a,'rematch',{room:roof.room,cat:'maru'});await api(a,'leave',{room:lonely.room});
  assert.equal(await rt(c,'bomberRooms/'+roof.room+'/rematch'),null);
  const refused=await api(a,'rematch',{room:roof.room,cat:'maru'});await api(c,'decline',{room:refused.room});
  assert.equal(await rt(c,'bomberRooms/'+roof.room+'/rematch'),null);
  // The daily cleaning removes old matches and their leftovers, nothing else.
  const fresh=await api(a,'find',{mapId:0}),stale='stale-room-000000',ago=Date.now()-7200000;
  await rt('admin','bomberRooms/'+stale,'PUT',{state:{status:'finished',createdAt:ago}});
  await rt('admin','bomberUsers/'+c.id+'/room','PUT',stale);
  await rt('admin',`bomberInvites/${c.id}/${stale}`,'PUT',{until:ago});
  process.env.GCLOUD_PROJECT=project;
  const admin=require('../../functions/node_modules/firebase-admin/lib/app');
  const app=admin.initializeApp({projectId:project});
  await require('../../functions/bomber_server.cjs').internals.clean();await admin.deleteApp(app);
  assert.equal(await rt('admin','bomberRooms/'+stale),null);assert.equal(await rt('admin','bomberUsers/'+c.id),null);
  assert.equal(await rt('admin','bomberInvites/'+c.id),null);assert((await rt(a,'bomberRooms/'+fresh.room)).state);
  await api(a,'leave',{room:fresh.room});
  // Writing more often must not buy speed: the margin grows with the time passed.
  // In its own room and last, so these writes do not delay the bomb's trigger.
  const runA=await api(a,'find',{mapId:0}),runB=await api(b,'find',{mapId:0});assert.equal(runA.room,runB.room);
  await api(a,'ready',{room:runA.room});await api(b,'ready',{room:runA.room});
  const runRoot='bomberRooms/'+runA.room,track=runRoot+'/motion/'+a.id;
  await rt('admin',runRoot+'/state/startsAt','PUT',Date.now()-1000);
  await rt('admin',runRoot+'/state/board/crates','PUT',{'9_9':true});
  const from=await rt(a,track),way=from.y>6?-1:1;let y=from.y;
  const step=(d,allowed)=>fetch(`http://${dbHost}/${track}.json?ns=${project}-default-rtdb&auth=${a.token}`,{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify(spot(from.x,y+way*d))}).then(r=>{if(r.ok)y+=way*d;else assert(!allowed,'an honest run was refused');});
  await step(.01);const start=await rt(a,track);
  for(let n=0;n<12;n++) await step(.18);
  const burst=await rt(a,track),moved=Math.abs(burst.y-start.y),limit=5.2*(burst.at-start.at)/1000+.001;
  assert(moved<=limit,`burst moved ${moved.toFixed(2)} tiles, limit ${limit.toFixed(2)}`);
  // An honest run, one report every 100 ms, is never refused.
  for(let n=0,last=Date.now();n<12;n++) {await sleep(100);const t=Date.now();await step(2.6*(t-last)/1000,true);last=t;}
  await api(a,'leave',{room:runA.room});
  console.log('Bomber emulator checks passed: matching, invitations, outfits, countdown, own motion, denied teleports/deletions/forged stats and authoritative bombs/results.');
}
main().catch(e=>{console.error(e);process.exitCode=1;});
