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

test('el dueño (anónimo) lee y escribe sus tareas', async () => {
  const db = env.authenticatedContext('alice', { firebase: { sign_in_provider: 'anonymous' } }).firestore();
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

test('colecciones fuera de users están cerradas', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(db, 'public/x'), { a: 1 }));
});
