'use strict';
const {onRequest} = require('firebase-functions/v2/https');
const {onDocumentDeleted} = require('firebase-functions/v2/firestore');
const {getDatabaseWithUrl} = require('firebase-admin/database');
const {initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const logger = require('firebase-functions/logger');
const reply = require('./http_error.cjs');
const {unpack, owns, transfer, variant, reshelve} = require('./inventory.cjs');
initializeApp();
Object.assign(exports, require('./bomber_server.cjs'));
const db = getFirestore();
const progress = uid => db.doc(`players/${uid}/progress/current`);
const listing = (core, name) => ({name, variants: core.cardVariants,
  updatedAt: FieldValue.serverTimestamp()});

function blocRoom(space) {
  const project = process.env.GCLOUD_PROJECT || db.projectId;
  return getDatabaseWithUrl(`https://${project}-default-rtdb.firebaseio.com`).ref(`blocPresenceV2/${space}`);
}

exports.blocPresence = onRequest({region: 'us-central1', cors: true, maxInstances: 3}, async (req, res) => {
  if (req.method !== 'POST') return res.sendStatus(405);
  try {
    return await grantPresence(req, res);
  } catch (error) {
    const answer = reply(error, e => logger.error('blocPresence', e));
    return res.status(answer.status).json(answer.body);
  }
});
async function grantPresence(req, res) {
  const token = (req.get('Authorization') || '').match(/^Bearer (.+)$/)?.[1];
  if (!token) return res.sendStatus(401);
  let uid;
  try {
    ({uid} = await getAuth().verifyIdToken(token, true));
  } catch (_) {
    return res.sendStatus(401);
  }
  const space = req.body?.space;
  if (typeof space !== 'string' || !/^[A-Za-z0-9]{20}$/.test(space)) return res.sendStatus(400);
  const member = db.doc(`spaces/${space}/members/${uid}`);
  const room = blocRoom(space);
  if (!(await member.get()).exists) return res.sendStatus(403);
  await room.child(`members/${uid}`).set(true);
  // Recheck after granting in case the membership was removed during the write.
  if (!(await member.get()).exists) {
    await room.update({[`members/${uid}`]: null, [`presence/${uid}`]: null});
    return res.sendStatus(403);
  }
  return res.json({ok: true});
}
exports.blocMemberRemoved = onDocumentDeleted({document: 'spaces/{space}/members/{uid}', retry: true}, async event => {
  const {space, uid} = event.params;
  // Retries help a short outage, not an error that would repeat for days.
  if (Date.now() - Date.parse(event.time) > 3600000) {
    logger.error('blocMemberRemoved: sin quitar tras una hora', {space});
    return;
  }
  if (!/^[A-Za-z0-9]{20}$/.test(space) || !/^[\w-]{1,128}$/.test(uid)) return;
  if ((await db.doc(`spaces/${space}/members/${uid}`).get()).exists) return;
  await blocRoom(space).update({[`members/${uid}`]: null, [`presence/${uid}`]: null});
});

exports.cardTrades = onRequest({region: 'us-central1', cors: true,
  maxInstances: 3, memory: '256MiB', timeoutSeconds: 30}, async (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({error: 'Usa POST.'});
  try {
    const token = (req.get('Authorization') || '').match(/^Bearer (.+)$/)?.[1];
    if (!token) return res.status(401).json({error: 'Inicia sesión con Google.'});
    // Cards change hands here: a closed session must not count.
    const {uid} = await getAuth().verifyIdToken(token, true);
    const input = req.body || {};
    if (input.action === 'publish') {
      const [saved, profile] = await Promise.all([progress(uid).get(), db.doc(`players/${uid}`).get()]);
      const {core} = unpack(saved.data());
      await db.doc(`card_collections/${uid}`).set(listing(core, profile.data()?.nickname || 'Jugador'));
      return res.json({ok: true});
    }
    if (input.action === 'unpublish') {
      await db.doc(`card_collections/${uid}`).delete();
      return res.json({ok: true});
    }
    if (input.action === 'view') {
      const target = input.target;
      if (typeof target !== 'string' || !/^[\w-]{1,128}$/.test(target)) throw Error('Usuario inválido.');
      const shared = await db.doc(`card_collections/${target}`).get();
      if (!shared.exists) throw Error('Este usuario aún no comparte su colección.');
      return res.json({name: shared.data().name, variants: shared.data().variants || {}});
    }
    if (input.action === 'propose') {
      const {target, give, receive, id} = input;
      if (typeof target !== 'string' || !/^[\w-]{1,128}$/.test(target) || target === uid)
        throw Error('Elige otro jugador.');
      if (typeof id !== 'string' || !/^[a-f0-9]{32}$/.test(id)) throw Error('Solicitud inválida.');
      variant(give); variant(receive);
      if (give === receive) throw Error('Elige dos cartas distintas.');
      const request = db.doc(`card_trades/${id}`);
      await db.runTransaction(async tx => {
        const [old, fromDoc, toDoc, visible, profile, pending] = await Promise.all([
          tx.get(request), tx.get(progress(uid)), tx.get(progress(target)),
          tx.get(db.doc(`card_collections/${target}`)), tx.get(db.doc(`players/${uid}`)),
          tx.get(db.collection('card_trades').where('fromUid', '==', uid).where('status', '==', 'pending').limit(10))]);
        if (old.exists) {
          if (old.data().fromUid === uid && old.data().toUid === target && old.data().give === give && old.data().receive === receive) return;
          throw Error('La solicitud ya existe.');
        }
        if (pending.size >= 10) throw Error('Puedes tener hasta 10 propuestas pendientes.');
        if (!visible.exists) throw Error('Este usuario no comparte su colección.');
        if (!owns({cardVariants: visible.data().variants || {}}, receive)) {
          throw Error('Esa variante no está en la colección compartida.');
        }
        if (!owns(unpack(fromDoc.data()).core, give) || !owns(unpack(toDoc.data()).core, receive))
          throw Error('Una de las cartas ya no está disponible.');
        tx.create(request, {fromUid: uid, toUid: target, name: profile.data()?.nickname || 'Jugador',
          give, receive, status: 'pending', updatedAt: FieldValue.serverTimestamp()});
      });
      return res.json({ok: true, id});
    }
    if (input.action === 'respond') {
      if (!/^[a-f0-9]{32}$/.test(input.id || '') || !['accept', 'reject', 'cancel'].includes(input.choice))
        throw Error('Respuesta inválida.');
      const request = db.doc(`card_trades/${input.id}`);
      await db.runTransaction(async tx => {
        const snap = await tx.get(request);
        if (!snap.exists) throw Error('Solicitud no encontrada.');
        const trade = snap.data();
        const actor = input.choice === 'cancel' ? trade.fromUid : trade.toUid;
        if (actor !== uid) throw Error('Esta solicitud no te pertenece.');
        if (trade.status !== 'pending') {
          if (trade.status === ({accept:'accepted',reject:'rejected',cancel:'cancelled'})[input.choice]) return;
          throw Error('La solicitud ya fue resuelta.');
        }
        if (input.choice === 'accept') {
          const fromRef = progress(trade.fromUid), toRef = progress(trade.toUid);
          const fromShelf = db.doc(`card_collections/${trade.fromUid}`), toShelf = db.doc(`card_collections/${trade.toUid}`);
          const [fromDoc, toDoc, fromShown, toShown] = await Promise.all([fromRef, toRef, fromShelf, toShelf].map(ref => tx.get(ref)));
          const [fromPayload, toPayload] = transfer(fromDoc.data(), toDoc.data(), trade.give, trade.receive, input.id);
          tx.update(fromRef, {payload: fromPayload, revision: fromDoc.data().revision + 1, updatedAt: FieldValue.serverTimestamp()});
          tx.update(toRef, {payload: toPayload, revision: toDoc.data().revision + 1, updatedAt: FieldValue.serverTimestamp()});
          // Whoever shares keeps an honest list; nobody starts sharing by trading.
          if (fromShown.exists) tx.update(fromShelf, {variants: reshelve(fromShown.data().variants, trade.give, trade.receive)});
          if (toShown.exists) tx.update(toShelf, {variants: reshelve(toShown.data().variants, trade.receive, trade.give)});
        }
        tx.update(request, {status: ({accept:'accepted',reject:'rejected',cancel:'cancelled'})[input.choice],
          updatedAt: FieldValue.serverTimestamp()});
      });
      return res.json({ok: true});
    }
    throw Error('Acción inválida.');
  } catch (error) {
    const answer = reply(error, e => logger.error('cardTrades', e));
    res.status(answer.status).json(answer.body);
  }
});
