// Pruebas de las reglas de Firestore con el emulador local.
// Ejecutar: npm install && npm test   (requiere Java 11+)
import { test, before, after } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, deleteDoc, serverTimestamp, collection, getDocs } from 'firebase/firestore';

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-moodydo',
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8') },
  });
});
after(() => env.cleanup());

const task = (id, extra = {}) => ({
  id,
  title: 'Estudiar',
  updatedAtMs: 1760000000000,
  deletedAtMs: null,
  syncedAt: serverTimestamp(),
  ...extra,
});

test('el dueño lee y escribe sus tareas', async () => {
  const db = env.authenticatedContext('alice', { firebase: { sign_in_provider: 'password' } }).firestore();
  await assertSucceeds(setDoc(doc(db, 'users/alice/tasks/t1'), task('t1')));
  await assertSucceeds(getDoc(doc(db, 'users/alice/tasks/t1')));
  await assertSucceeds(getDocs(collection(db, 'users/alice/tasks')));
  await assertSucceeds(deleteDoc(doc(db, 'users/alice/tasks/t1')));
});

test('otro usuario no puede leer ni escribir datos ajenos', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'users/alice/tasks/t2'), { id: 't2', updatedAtMs: 1 });
  });
  const bob = env.authenticatedContext('bob').firestore();
  await assertFails(getDoc(doc(bob, 'users/alice/tasks/t2')));
  await assertFails(getDocs(collection(bob, 'users/alice/tasks')));
  await assertFails(setDoc(doc(bob, 'users/alice/tasks/t3'), task('t3')));
  await assertFails(deleteDoc(doc(bob, 'users/alice/tasks/t2')));
});

test('sin autenticación todo se deniega', async () => {
  const anon = env.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(anon, 'users/alice/tasks/t2')));
  await assertFails(setDoc(doc(anon, 'users/alice/tasks/t9'), task('t9')));
});

test('se validan forma y sello del servidor', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(db, 'users/alice/tasks/t4'), task('otro-id')));
  await assertFails(setDoc(doc(db, 'users/alice/tasks/t5'), task('t5', { updatedAtMs: 'ayer' })));
  await assertFails(setDoc(doc(db, 'users/alice/tasks/t6'), task('t6', { syncedAt: 123 })));
  await assertFails(setDoc(doc(db, 'users/alice/tasks/t7'), task('t7', { title: 'x'.repeat(501) })));
});

test('perfil: solo el dueño y con campos permitidos', async () => {
  const db = env.authenticatedContext('alice').firestore();
  const profile = { profile: { context: 'student' }, profileUpdatedAtMs: 1, schemaVersion: 1, syncedAt: serverTimestamp() };
  await assertSucceeds(setDoc(doc(db, 'users/alice'), profile));
  await assertFails(setDoc(doc(db, 'users/alice'), { ...profile, admin: true }));
  const bob = env.authenticatedContext('bob').firestore();
  await assertFails(getDoc(doc(bob, 'users/alice')));
});

test('eventos sin fecha u hora se rechazan; tareas sin fecha se aceptan', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(doc(db, 'users/alice/tasks/t10'), task('t10', { type: 'task', scheduledDate: null })));
  await assertFails(setDoc(doc(db, 'users/alice/tasks/t11'), task('t11', { type: 'event', scheduledDate: null, scheduledHour: null })));
  await assertSucceeds(setDoc(doc(db, 'users/alice/tasks/t12'), task('t12', { type: 'event', scheduledDate: '2026-10-30T00:00:00.000', scheduledHour: 9 })));
  // Un evento de todo el día no tiene hora; solo eso exime de ella.
  await assertSucceeds(setDoc(doc(db, 'users/alice/tasks/t13'), task('t13', { type: 'event', allDay: true, scheduledDate: '2026-10-30T00:00:00.000', scheduledHour: null })));
  await assertFails(setDoc(doc(db, 'users/alice/tasks/t14'), task('t14', { type: 'event', allDay: false, scheduledDate: '2026-10-30T00:00:00.000', scheduledHour: null })));
  await assertFails(setDoc(doc(db, 'users/alice/tasks/t15'), task('t15', { type: 'event', allDay: true, scheduledDate: null })));
  // Una lápida de evento no necesita fecha.
  await assertSucceeds(setDoc(doc(db, 'users/alice/tasks/t12'), { id: 't12', updatedAtMs: 2, deletedAtMs: 2, syncedAt: serverTimestamp() }));
});

const log = (key, extra = {}) => ({ dateKey: key, energy: 70, mood: null, skipped: false, updatedAt: '2026-10-29T12:00:00.000Z', updatedAtMs: 1, syncedAt: serverTimestamp(), ...extra });

test('registros diarios: solo el dueño, id de fecha y energía 0-100', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(doc(alice, 'users/alice/dailyLogs/2026-10-29'), log('2026-10-29')));
  await assertFails(setDoc(doc(alice, 'users/alice/dailyLogs/hoy'), log('hoy')));
  await assertFails(setDoc(doc(alice, 'users/alice/dailyLogs/2026-10-30'), log('2026-10-31')));
  await assertFails(setDoc(doc(alice, 'users/alice/dailyLogs/2026-10-30'), log('2026-10-30', { energy: 140 })));
  await assertFails(setDoc(doc(alice, 'users/alice/dailyLogs/2026-10-30'), log('2026-10-30', { diagnostico: 'x' })));
  const bob = env.authenticatedContext('bob').firestore();
  await assertFails(getDoc(doc(bob, 'users/alice/dailyLogs/2026-10-29')));
  await assertFails(setDoc(doc(bob, 'users/alice/dailyLogs/2026-10-28'), log('2026-10-28')));
  const guest = env.unauthenticatedContext().firestore();
  await assertFails(setDoc(doc(guest, 'users/alice/dailyLogs/2026-10-27'), log('2026-10-27')));
});

test('dos cuentas de prueba quedan aisladas en todas las colecciones', async () => {
  const a = env.authenticatedContext('cuenta-a').firestore();
  const b = env.authenticatedContext('cuenta-b').firestore();
  await assertSucceeds(setDoc(doc(a, 'users/cuenta-a/tasks/x'), task('x')));
  await assertSucceeds(setDoc(doc(b, 'users/cuenta-b/tasks/y'), task('y')));
  for (const path of ['users/cuenta-b', 'users/cuenta-b/tasks/y']) {
    await assertFails(getDoc(doc(a, path)));
  }
  await assertFails(getDocs(collection(a, 'users/cuenta-b/tasks')));
  await assertFails(getDocs(collection(b, 'users/cuenta-a/tasks')));
  await assertFails(getDocs(collection(a, 'users/cuenta-b/dailyLogs')));
});

test('colecciones fuera de users están cerradas', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(db, 'public/x'), { a: 1 }));
});
