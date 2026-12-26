'use strict';
const config = {columns:11,rows:13,speed:2.6,fuse:2800,fire:650,match:180000,grace:10000,resultGrace:650,tieWindow:250,heartbeat:1500,
  maxRange:5,maxBombs:3,maxSpeed:1.5,drop:30,suddenDeath:45000,closeWarning:1500,closeEvery:2500,closeBatches:16,closeGrace:500};
const key=(x,y)=>`${x}_${y}`;
function hash(seed,x,y) { return ((seed ^ Math.imul(x+17,73856093) ^ Math.imul(y+31,19349663)) >>> 0); }
function board(seed, columns=config.columns, rows=config.rows, mapId=0) {
  const walls={}, crates={};
  for(let y=0;y<rows;y++) for(let x=0;x<columns;x++) {
    const k=key(x,y);
    if(x===0 || y===0 || x===columns-1 || y===rows-1 || (x%2===0 && y%2===0 && !(mapId===1 && (y===4||y===rows-5)) && !(mapId===3 && (x===4||x===columns-5)))) walls[k]=true;
    else {
      const spawn=(x<=2 && y>=rows-3)||(x>=columns-3 && y<=2);
      const mx=Math.min(x,columns-1-x),my=Math.min(y,rows-1-y);
      if(!spawn && hash(seed,mx,my)%100<[62,48,72,57][mapId]) crates[k]=true;
    }
  }
  return {columns,rows,seed,mapId,walls,crates};
}
function player() { return {alive:true,range:2,maxBombs:1,speed:1,paw:false,shieldUntil:0,immuneUntil:0,boxUntil:0,stunUntil:0}; }
function create(seed,uid,mapId=0) { return {status:'waiting',suddenDeath:true,createdAt:Date.now(),board:board(seed,config.columns,config.rows,mapId),players:{[uid]:player()},bombs:{},powers:{},events:{}}; }
const plans={};
/** Sudden death: [square, ms after the start], in mirrored pairs. It must give
 * the same as `bomberClosing` in bomber_simulation.dart. Phones that do not
 * know it still see the walls, which are part of the arena. */
function closing(columns=config.columns,rows=config.rows,mapId=0) {
  const id=`${columns}_${rows}_${mapId}`;if(plans[id]) return plans[id];
  const {walls}=board(0,columns,rows,mapId),pairs=[];
  for(let ring=1;ring<Math.floor(Math.min(columns,rows)/2)-1;ring++) {
    const right=columns-1-ring,bottom=rows-1-ring,path=[];
    for(let x=ring;x<right;x++) path.push([x,ring]);
    for(let y=ring;y<bottom;y++) path.push([right,y]);
    for(let x=right;x>ring;x--) path.push([x,bottom]);
    for(let y=bottom;y>ring;y--) path.push([ring,y]);
    const half=Math.floor(path.length/2);
    for(let i=0;i<half;i++) if(!walls[key(...path[i])]) pairs.push([key(...path[i]),key(...path[i+half])]);
  }
  const first=config.match-config.suddenDeath+config.closeWarning;
  return plans[id]=pairs.flatMap((pair,i)=>pair.map(k=>[k,first+Math.floor(i*config.closeBatches/pairs.length)*config.closeEvery]));
}
/** Raises the walls due at [time], with what was on those squares. */
function shut(s,time) {
  if(!s.suddenDeath||time-s.startsAt<config.match-config.suddenDeath) return;
  for(const [k,after] of closing(s.board.columns,s.board.rows,s.board.mapId||0)) {
    if(s.startsAt+after>time||s.board.walls[k]) continue;
    s.board.walls[k]=true;delete s.board.crates[k];delete s.powers[k];
    for(const [id,b] of Object.entries(s.bombs)) if(key(b.x,b.y)===k) delete s.bombs[id];
  }
}
/** A report from before the wall may be of a cat that was leaving: it has a
 * moment to say so. The rules refuse any step into a wall. */
function crush(s,motions,now) {
  if(!s.suddenDeath) return;
  for(const [k,after] of closing(s.board.columns,s.board.rows,s.board.mapId||0)) {
    const at=s.startsAt+after;if(at>now) continue;
    for(const [uid,p] of Object.entries(s.players)) {
      const m=motions[uid];if(!p.alive||!m) continue;
      const p2=motionOf(m);
      if(key(Math.floor(p2.x),Math.floor(p2.y))===k&&(m.at>=at||now-at>=config.closeGrace)) p.alive=false;
    }
  }
}
function blast(s,x,y,range) {
  const cells=[key(x,y)];
  for(const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]) for(let n=1;n<=range;n++) {
    const k=key(x+n*dx,y+n*dy); if(s.board.walls[k]) break;
    cells.push(k); if(s.board.crates[k]) break;
  }
  return cells;
}
function drop(seed,x,y,now) {
  const roll=hash(seed,x,y); if(roll%100>=config.drop) return null;
  const typeRoll=(roll>>>8)%100;
  const type=typeRoll<34?'yarn':typeRoll<59?'tuna':typeRoll<84?'fish':typeRoll<92?'box':typeRoll<98?'paw':'cake';
  return {type,x,y,availableAt:now+200};
}
function active(s,now) { return s.status==='playing' && now>=s.startsAt; }
function still(m) { return m.vx===0 && m.vy===0; }
function motionOf(m) { return {x:Number(m?.x)||1.5,y:Number(m?.y)||1.5}; }
function hit(s,motions,cells,now) {
  for(const [uid,p] of Object.entries(s.players)) {
    if (!motions[uid]) continue;
    const m=motionOf(motions[uid]);
    if(!p.alive || !cells.has(key(Math.floor(m.x),Math.floor(m.y))) || p.immuneUntil>now) continue;
    if(p.paw || p.shieldUntil>now) {
      const cake=p.shieldUntil>now;
      p.paw=false; p.shieldUntil=0; p.immuneUntil=now+800; p.stunUntil=now+300;
      if(cake) p.boxUntil=Math.max(p.boxUntil,now+2000);
    } else p.alive=false;
  }
}
function finish(s,now,deathAt=now) {
  if(!['playing','settling'].includes(s.status)) return;
  const alive=Object.keys(s.players).filter(u=>s.players[u].alive);
  if(Object.keys(s.players).length!==2) return;
  if(alive.length===1 && !s.resultPending) {
    s.status='settling';s.resultPending={cutoffAt:deathAt+config.tieWindow,finalizeAt:now+config.resultGrace};
  }
  if(alive.length===0 || (s.resultPending && now>=s.resultPending.finalizeAt) || (!s.resultPending && now-s.startsAt>=config.match)) {
    s.status='finished';s.result={winner:alive.length===1?alive[0]:'draw',at:now};delete s.resultPending;
  }
}
function advance(s,motions={},now=Date.now()) {
  s.bombs||={};s.powers||={};s.events||={};s.board.crates||={};
  if(s.status==='settling') {
    for(const [uid,m] of Object.entries(motions)) contact(s,uid,m,now,false);
    finish(s,now);return s;
  }
  if(!active(s,now)) return s;
  const due=Object.keys(s.bombs).filter(id=>s.bombs[id].explodeAt<=now).map(id=>({id,at:s.bombs[id].explodeAt}));
  const processed=new Set(),lit=[];
  while(due.length) {
    due.sort((a,b)=>a.at-b.at);
    const {id,at}=due.shift();shut(s,at); if(processed.has(id) || !s.bombs[id]) continue;
    processed.add(id); const b=s.bombs[id],cells=blast(s,b.x,b.y,b.range);
    for(const k of cells) {
      if(s.board.crates[k]) { delete s.board.crates[k]; const [x,y]=k.split('_').map(Number);
        const power=drop(s.board.seed,x,y,at); if(power) s.powers[k]=power; }
      else if(s.powers[k] && s.powers[k].availableAt<=at) delete s.powers[k];
      for(const [other,v] of Object.entries(s.bombs)) if(other!==id && key(v.x,v.y)===k) due.push({id:other,at:Math.min(at,v.explodeAt)});
    }
    delete s.bombs[id];
    s.events[id]={cells,at,until:at+config.fire,owner:b.owner};lit.push(s.events[id]);
  }
  shut(s,now);
  // A late server can find the flame already over: a report made inside it counts.
  for(const e of lit) for(const [uid,m] of Object.entries(motions))
    if(m.at>=e.at && m.at<e.until) hit(s,{[uid]:m},new Set(e.cells),m.at);
  const flames=new Set(Object.values(s.events).filter(e=>e.until>now).flatMap(e=>e.cells));
  // Old motion can describe a tile the cat has already left during a network stall.
  // A cat standing still only reports once per second, and it is still there.
  const fresh=Object.fromEntries(Object.entries(motions).filter(([,m])=>!Number.isFinite(m.at)||now-m.at<=(still(m)?config.heartbeat:250)));
  hit(s,fresh,flames,now); crush(s,motions,now); finish(s,now);
  for(const [id,e] of Object.entries(s.events)) if(e.until<now-30000) delete s.events[id];
  return s;
}
function place(s,uid,id,motions,now=Date.now(),requestedCell=null) {
  if(s.bombs?.[id] || s.events?.[id]) return s;
  const p=s.players[uid]; if(!active(s,now) || !p?.alive || p.stunUntil>now) throw Error('Aún no puedes colocar una bomba.');
  const m=motionOf(motions[uid]);
  let x=Math.floor(m.x),y=Math.floor(m.y);
  if(requestedCell!==null) {
    if(typeof requestedCell!=='string'||!/^\d{1,2}_\d{1,2}$/.test(requestedCell)) throw Error('Casilla de bomba inválida.');
    [x,y]=requestedCell.split('_').map(Number);
    if(Math.abs(m.x-x-.5)>1.25 || Math.abs(m.y-y-.5)>1.25) throw Error('La posición cambió. Coloca la bomba de nuevo.');
  }
  if(x<1||y<1||x>=s.board.columns-1||y>=s.board.rows-1) throw Error('Casilla de bomba inválida.');
  const k=key(x,y);
  s.bombs||={};
  if(s.board.walls[k] || s.board.crates[k] || Object.values(s.bombs).some(b=>key(b.x,b.y)===k)) throw Error('Esta casilla ya está ocupada.');
  if(Object.values(s.bombs).filter(b=>b.owner===uid).length>=p.maxBombs) throw Error('Espera a que explote tu bomba.');
  s.bombs[id]={owner:uid,x,y,range:p.range,createdAt:now,explodeAt:now+config.fuse};
  return s;
}
function pickup(s,uid,k,motions,now=Date.now()) {
  const p=s.players[uid],item=s.powers?.[k],m=motionOf(motions[uid]);
  if(!active(s,now)||!p?.alive||!item||item.availableAt>now || Math.hypot(m.x-item.x-.5,m.y-item.y-.5)>.6) return s;
  switch(item.type) {
    case 'yarn':p.range=Math.min(config.maxRange,p.range+1);break;
    case 'tuna':p.maxBombs=Math.min(config.maxBombs,p.maxBombs+1);break;
    case 'fish':p.speed=Math.min(config.maxSpeed,p.speed*1.15);break;
    case 'box':p.boxUntil=now+4000;break;
    case 'paw':p.paw=true;break;
    case 'cake':p.shieldUntil=now+5000;break;
  }
  delete s.powers[k];return s;
}
/** [before] is the previous report: a cat seen on the same tile before the end
 * of a flame and after it was standing in it. */
function contact(s,uid,motion,now=Date.now(),finalize=true,before=null) {
  if (!['playing','settling'].includes(s.status) || !motion || !s.players[uid]?.alive) return s;
  if(!Number.isFinite(motion.at) || motion.at<s.startsAt || (s.resultPending && motion.at>s.resultPending.cutoffAt)) return s;
  const at=motion.at, flames=new Set(Object.values(s.events||{})
    .filter(e=>at>=e.at && at<e.until).flatMap(e=>e.cells));
  hit(s,{[uid]:motion},flames,at);
  if(before && before.cell===motion.cell) for(const e of Object.values(s.events||{}))
    if(before.at<e.until && at>=e.until && e.at>=s.startsAt) hit(s,{[uid]:motion},new Set(e.cells),Math.max(e.at,before.at));
  if(finalize) finish(s,now,at);return s;
}
module.exports={config,key,hash,board,player,create,blast,advance,place,pickup,drop,contact,closing};
