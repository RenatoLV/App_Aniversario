'use strict';
const {onRequest}=require('firebase-functions/v2/https');
const {onValueCreated,onValueWritten}=require('firebase-functions/v2/database');
const {getAuth}=require('firebase-admin/auth');
const {getDatabaseWithUrl}=require('firebase-admin/database');
const {getFirestore}=require('firebase-admin/firestore');
const crypto=require('node:crypto'),E=require('./bomber_engine.cjs');
const {onSchedule}=require('firebase-functions/v2/scheduler');
const logger=require('firebase-functions/logger'),reply=require('./http_error.cjs');
const instance=`${process.env.GCLOUD_PROJECT||'cumplemes'}-default-rtdb`;
const database=()=>getDatabaseWithUrl(`https://${instance}.firebaseio.com`);
const room=id=>database().ref(`bomberRooms/${id}`);
const validRoom=id=>typeof id==='string'&&/^[-\w]{10,80}$/.test(id);
async function member(uid,cat) {
  if(!['maru','lady','milo','nube'].includes(cat)) throw Error('Elige un gatito válido.');
  const [profile,saved]=await Promise.all([getFirestore().doc(`players/${uid}`).get(),getFirestore().doc(`players/${uid}/progress/current`).get()]);
  let care={};try {care=JSON.parse(JSON.parse(saved.data()?.payload||'{}')['rincon.v1']||'{}').catCare||{};} catch (_) {}
  return {name:(profile.data()?.nickname||'Gatito').slice(0,40),cat,outfit:clothes(care?.[cat]?.outfit)};
}
/** The rival's phone draws this: only the four slots, with short ids. */
const clothes=outfit=>Object.fromEntries(['neck','head','eyes','body'].map(slot=>[slot,outfit?.[slot]])
  .filter(([,id])=>typeof id==='string'&&/^[\w-]{1,60}$/.test(id)));
function motion(first,board) {const x=first?1.5:board.columns-1.5,y=first?board.rows-1.5:1.5;return {x,y,gx:Math.floor(x),gy:Math.floor(y),cell:E.key(Math.floor(x),Math.floor(y)),vx:0,vy:0,at:Date.now()};}
/** Two arenas chosen, one queue: the draw decides. The seed stays the same. */
function arenaFor(state,mapId,draw) {
  const board=state.board;
  if(mapId!==undefined&&mapId!==board.mapId&&draw()===1) state.board=E.board(board.seed,board.columns,board.rows,mapId);
}
async function join(id,uid,kitten,mapId) {
  const pick=crypto.randomInt(2);
  const joined=await room(id).transaction(data=>{
    if(!data) return data; // A cold RTDB transaction retries with the server value.
    if(data.members?.[uid] && ['ready','playing','settling'].includes(data.state.status)) return data;
    if(data.state.status!=='waiting'||Date.now()-data.state.createdAt>WAIT||data.members[uid]||Object.keys(data.members).length!==1) return;
    if(data.invitedUid&&data.invitedUid!==uid) return;
    arenaFor(data.state,mapId,()=>pick);
    data.members[uid]=kitten;data.state.players[uid]=E.player();data.state.status='ready';
    data.motion[uid]=motion(false,data.state.board);data.presence[uid]={online:true,at:Date.now()};return data;
  });
  if(!joined.committed||!joined.snapshot.child('members').child(uid).exists()) throw Error('La invitación expiró o la sala ya está ocupada.');
  await database().ref(`bomberUsers/${uid}/room`).set(id);
}
/** Who waits longest plays first: one ticket at a time, taken or left. */
async function meet(slotRef,uid,mine,kitten,mapId) {
  let candidate=null;const ticket=()=>({uid,room:mine.key,until:Date.now()+TICKET});
  await slotRef.transaction(slot=>{candidate=null;if(slot&&slot.uid!==uid&&slot.until>Date.now()) {candidate=slot;return null;}return ticket();});
  if(!candidate) return mine.key;
  try {await join(candidate.room,uid,kitten,mapId);await mine.remove();return candidate.room;}
  catch (_) {await slotRef.transaction(slot=>slot||ticket());return mine.key;}
}
const WAIT=60000,TICKET=60000;
/** Takes back an offer to play again, so nobody meets an empty room. */
async function withdraw(id,data) {
  if(validRoom(data?.rematchOf)) await room(data.rematchOf).child('rematch').transaction(slot=>slot?.room===id?null:slot);
}
/** A room worth returning to: nobody can join one after its waiting time. */
const open=(s,now=Date.now())=>['waiting','ready'].includes(s?.status)?now-s.createdAt<WAIT
  :['playing','settling'].includes(s?.status)&&now-s.startsAt<E.config.match+E.config.grace;
/** Only the state is locked: steps are written 10 times per second per cat and
 * would make a transaction over the whole room start again each time. */
async function settle(id,action) {
  const ref=room(id),[motions,presence]=(await Promise.all([ref.child('motion').get(),ref.child('presence').get()])).map(v=>v.val()||{});
  return ref.child('state').transaction(s=>{
    if(!s) return s;
    const now=Date.now();
    E.advance(s,motions,now);
    if(s.status==='playing'&&now>=s.startsAt) {
      const missing=Object.keys(s.players).filter(uid=>presence[uid]?.online===false&&now-(presence[uid].at||0)>E.config.grace);
      if(missing.length) {s.status='abandoned';s.result={winner:missing.length===1?Object.keys(s.players).find(u=>u!==missing[0]):'draw',at:now};}
    }
    if(action) action(s,motions,now);return s;
  });
}
async function finishPending(id) {
  const pending=(await room(id).child('state/resultPending').get()).val();
  if(!pending) return;
  await new Promise(resolve=>setTimeout(resolve,Math.max(0,Math.min(E.config.resultGrace,pending.finalizeAt-Date.now()))));
  await settle(id);
}
exports.bomberMatch=onRequest({region:'us-central1',cors:true,maxInstances:4,memory:'256MiB',timeoutSeconds:30},async(req,res)=>{
  if(req.method!=='POST') return res.status(405).json({error:'Usa POST.'});
  try {
    const token=(req.get('Authorization')||'').match(/^Bearer (.+)$/)?.[1];if(!token) return res.status(401).json({error:'Inicia sesión con Google.'});
    const {uid}=await getAuth().verifyIdToken(token),input=req.body||{},rtdb=database();
    if(['find','invite','accept','rematch'].includes(input.action)) {
      const assigned=(await rtdb.ref(`bomberUsers/${uid}/room`).get()).val();
      if(validRoom(assigned)) {
        const old=(await room(assigned).child('state').get()).val();
        if(open(old)) {
          if(['find','rematch'].includes(input.action)||(input.action==='accept'&&input.room===assigned)) return res.json({room:assigned});throw Error('Termina o cancela tu partida anterior.');
        }
      }
      const kitten=await member(uid,input.cat||'maru');
      if(input.action==='accept') {
        if(!validRoom(input.room)) throw Error('Invitación inválida.');
        const invite=rtdb.ref(`bomberInvites/${uid}/${input.room}`),data=(await invite.get()).val();
        if(!data||data.until<Date.now()) throw Error('Esta invitación expiró.');
        await join(input.room,uid,kitten);await invite.remove();return res.json({room:input.room});
      }
      let mapId=input.mapId??0,target=input.action==='invite'?input.target:null;
      if(input.action==='rematch') {
        if(!validRoom(input.room)) throw Error('Sala inválida.');
        const old=(await room(input.room).get()).val();
        if(!old?.members?.[uid]) throw Error('No perteneces a esta partida.');
        target=Object.keys(old.members).find(u=>u!==uid);
        if(!target||!['finished','abandoned'].includes(old.state.status)) throw Error('Esta partida todavía no termina.');
        mapId=old.state.board.mapId||0;
      }
      if(!Number.isInteger(mapId)||mapId<0||mapId>3) throw Error('Arena inválida.');
      if(input.action==='invite'&&(typeof input.target!=='string'||input.target===uid||!/^[\w-]{1,128}$/.test(input.target)||(await getFirestore().doc(`user_directory/${input.target}`).get()).exists===false)) throw Error('Jugador no disponible.');
      const myRoom=room(rtdb.ref('bomberRooms').push().key),seed=crypto.randomInt(0,2147483647);
      await myRoom.set({members:{[uid]:kitten},state:E.create(seed,uid,mapId),motion:{[uid]:motion(true,E.board(seed,E.config.columns,E.config.rows,mapId))},presence:{[uid]:{online:true,at:Date.now()}},...(target?{invitedUid:target}:{}),...(input.action==='rematch'?{rematchOf:input.room}:{})});
      let chosen=myRoom.key;
      if(input.action==='find') chosen=await meet(rtdb.ref('bomberLobby/all'),uid,myRoom,kitten,mapId);
      if(input.action==='rematch') chosen=await meet(room(input.room).child('rematch'),uid,myRoom,kitten);
      // Whoever already left the results finds the rematch among the invitations.
      if(target&&chosen===myRoom.key) await rtdb.ref(`bomberInvites/${target}/${chosen}`).set({room:chosen,name:kitten.name,fromUid:uid,mapId,until:Date.now()+TICKET});
      else if(target) await rtdb.ref(`bomberInvites/${uid}/${chosen}`).remove();
      await rtdb.ref(`bomberUsers/${uid}/room`).set(chosen);return res.json({room:chosen});
    }
    if(input.action==='decline') {if(!validRoom(input.room)) throw Error('Invitación inválida.');await rtdb.ref(`bomberInvites/${uid}/${input.room}`).remove();
      const wanted=room(input.room);
      if((await wanted.child('invitedUid').get()).val()===uid) await wanted.child('state').transaction(s=>{
        if(s?.status!=='waiting') return s;
        s.status='abandoned';s.declined=true;s.result={winner:'draw',at:Date.now()};return s;
      });
      await withdraw(input.room,{rematchOf:(await wanted.child('rematchOf').get()).val()});
      return res.json({ok:true});}
    if(!validRoom(input.room)) throw Error('Sala inválida.');
    const ref=room(input.room),data=(await ref.get()).val();if(!data?.members?.[uid]) throw Error('No perteneces a esta partida.');
    let picked; // Only a pickup answers it; the phone gives the power back on false.
    if(input.action==='ready') {
      await ref.child('state').transaction(s=>{
        if(!s||!['ready','waiting'].includes(s.status)) return s;s.ready||={};s.ready[uid]=true;
        if(Object.keys(s.players).length===2&&Object.keys(s.players).every(u=>s.ready[u])) {s.status='playing';s.startsAt=Date.now()+3000;}return s;
      });
    } else if(input.action==='bomb') {
      if(typeof input.id!=='string'||!/^[a-f0-9]{32}$/.test(input.id)) throw Error('Bomba inválida.');await settle(input.room,(s,m,n)=>E.place(s,uid,input.id,m,n,input.cell??null));
    } else if(input.action==='pickup') {
      if(typeof input.cell!=='string'||!/^\d{1,2}_\d{1,2}$/.test(input.cell)) throw Error('Poder inválido.');await settle(input.room,(s,m,n)=>{const was=!!s.powers?.[input.cell];E.pickup(s,uid,input.cell,m,n);picked=was&&!s.powers?.[input.cell];});
    } else if(input.action==='sync') {
      await settle(input.room,(s,_,now)=>{if(['waiting','ready'].includes(s.status)&&now-s.createdAt>WAIT) {s.status='abandoned';s.result={winner:'draw',at:now};}});
    } else if(input.action==='leave') {
      await ref.child('state').transaction(s=>{if(!s||['finished','abandoned'].includes(s.status)) return s;s.status='abandoned';s.result={winner:Object.keys(s.players).find(u=>u!==uid)||'draw',at:Date.now()};return s;});
      await rtdb.ref('bomberLobby/all').transaction(slot=>slot?.uid===uid&&slot.room===input.room?null:slot);
      if(data.invitedUid) await rtdb.ref(`bomberInvites/${data.invitedUid}/${input.room}`).remove();
      await withdraw(input.room,data);
    } else throw Error('Acción inválida.');
    return res.json({ok:true,picked});
  } catch(error) {const answer=reply(error,e=>logger.error('bomberMatch',e));return res.status(answer.status).json(answer.body);}
});
/** Retries help a short outage, not a match that ended long ago. */
const expired=event=>Date.now()-Date.parse(event.time)>15000;
exports.bomberBomb=onValueCreated({ref:'/bomberRooms/{room}/state/bombs/{bomb}',instance,region:'us-central1',maxInstances:6,memory:'256MiB',timeoutSeconds:30,retry:true},async event=>{
  if(expired(event)) return;
  const bomb=event.data.val();await new Promise(resolve=>setTimeout(resolve,Math.max(0,Math.min(E.config.fuse,bomb.explodeAt-Date.now()))));await settle(event.params.room);await finishPending(event.params.room);
});
// Timestamped motion catches a cat walking into a blast after detonation,
// including an event delivered after the short visual flame has faded.
const touches=(flames,motion,before)=>flames.some(e=>e.cells.includes(motion.cell)
  &&motion.at>=e.at&&(motion.at<e.until||before?.cell===motion.cell&&before.at<e.until));
exports.bomberContact=onValueWritten({ref:'/bomberRooms/{room}/motion/{uid}',instance,region:'us-central1',maxInstances:6,memory:'256MiB',timeoutSeconds:30,retry:true},async event=>{
  const motion=event.data.after.val(),before=event.data.before.val();if(!motion||expired(event)) return;
  // Only the flames: this runs on every step and the state holds the arena.
  const flames=Object.values((await room(event.params.room).child('state/events').get()).val()||{});
  if(!touches(flames,motion,before)) return;
  await settle(event.params.room,(current,motions,now)=>{
    E.contact(current,event.params.uid,motion,now,true,before);
    for(const [uid,m] of Object.entries(motions)) E.contact(current,uid,m,now);
  });
  await finishPending(event.params.room);
});
/** Matches, invitations and pointers are useless after an hour. */
async function clean(now=Date.now()) {
  const rtdb=database(),limit=now-3600000,updates={};
  const old=(await rtdb.ref('bomberRooms').orderByChild('state/createdAt').endAt(limit).limitToFirst(500).get()).val()||{};
  for(const id of Object.keys(old)) updates[`bomberRooms/${id}`]=null;
  const [invites,users]=(await Promise.all(['bomberInvites','bomberUsers'].map(p=>rtdb.ref(p).get()))).map(v=>v.val()||{});
  for(const [uid,list] of Object.entries(invites)) for(const [id,invite] of Object.entries(list)) if(!(invite.until>limit)) updates[`bomberInvites/${uid}/${id}`]=null;
  for(const [uid,user] of Object.entries(users)) if(old[user.room]) updates[`bomberUsers/${uid}`]=null;
  if(Object.keys(updates).length) await rtdb.ref().update(updates);
  return Object.keys(old).length;
}
exports.bomberCleanup=onSchedule({schedule:'every day 05:00',timeZone:'America/Santiago',region:'us-central1',maxInstances:1,memory:'256MiB'},async()=>{
  logger.info('Salas antiguas borradas',{rooms:await clean()});
});
Object.defineProperty(module.exports,'internals',{value:{open,clean,touches,clothes,arenaFor},enumerable:false});
