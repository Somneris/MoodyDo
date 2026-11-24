// Qué hace: aprovisiona la cuenta de prueba y carga el escenario de la semana.
// Depende de: build/seed/week_scenario.json, lib/firebase_options.dart y el SDK web
//   de Firebase instalado en test/firestore_rules.
//
// Uso (desde la raíz del repositorio):
//   dart run tool/export_week_scenario.dart
//   cd test/firestore_rules && npm install && cd ../..
//   $env:MOODYDO_TEST_EMAIL="usuario@example.com"; $env:MOODYDO_TEST_PASSWORD="<contraseña>"
//   node tool/seed_test_account.mjs
//
// - Las credenciales se leen de variables de entorno: nunca se escriben en
//   archivos ni en Firestore.
// - Usa la configuración PÚBLICA del cliente web (lib/firebase_options.dart)
//   y las reglas normales de seguridad: no requiere credenciales de
//   administrador.
// - Solo opera sobre el proyecto de desarrollo moodydo-783ef.
// - Idempotente: los documentos usan ids `week2026-…`; repetir la carga
//   reemplaza solo esos documentos si no se editaron después, y nunca toca
//   otros datos del usuario. El perfil y los registros diarios solo se
//   escriben si todavía no existen.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const require = createRequire(join(root, 'test/firestore_rules/package.json'));
const { initializeApp } = require('firebase/app');
const { getAuth, signInWithEmailAndPassword, createUserWithEmailAndPassword, connectAuthEmulator } = require('firebase/auth');
const { getFirestore, doc, getDoc, getDocs, collection, setDoc, serverTimestamp, connectFirestoreEmulator } = require('firebase/firestore');

const email = process.env.MOODYDO_TEST_EMAIL;
const password = process.env.MOODYDO_TEST_PASSWORD;
if (!email || !password) {
  console.error('Define MOODYDO_TEST_EMAIL y MOODYDO_TEST_PASSWORD.');
  process.exit(1);
}

// Configuración pública del cliente web generada por FlutterFire.
const options = readFileSync(join(root, 'lib/firebase_options.dart'), 'utf8');
const web = options.slice(options.indexOf('FirebaseOptions web'));
const field = (name) => web.match(new RegExp(`${name}: '([^']+)'`))[1];
const config = {
  apiKey: field('apiKey'),
  appId: field('appId'),
  messagingSenderId: field('messagingSenderId'),
  projectId: field('projectId'),
  authDomain: field('authDomain'),
};
if (config.projectId !== 'moodydo-783ef') {
  console.error(`Proyecto inesperado (${config.projectId}). Solo se permite moodydo-783ef.`);
  process.exit(1);
}

const scenario = JSON.parse(readFileSync(join(root, process.env.MOODYDO_SCENARIO ?? 'build/seed/week_scenario.json'), 'utf8'));
const app = initializeApp(config);
const auth = getAuth(app);
const db = getFirestore(app);
// Para probar la carga sin tocar el proyecto real:
//   firebase emulators:exec --only auth,firestore --project moodydo-783ef "node tool/seed_test_account.mjs"
// con MOODYDO_SEED_EMULATOR=1.
if (process.env.MOODYDO_SEED_EMULATOR === '1') {
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
  console.log('Usando los emuladores locales.');
}

let created = false;
let user;
try {
  user = (await signInWithEmailAndPassword(auth, email, password)).user;
} catch (error) {
  if (error.code === 'auth/user-not-found' || error.code === 'auth/invalid-credential') {
    try {
      user = (await createUserWithEmailAndPassword(auth, email, password)).user;
      created = true;
    } catch (createError) {
      if (createError.code === 'auth/email-already-in-use') {
        console.error('La cuenta existe pero la contraseña no coincide. No se modificó nada.');
      } else {
        console.error(`No se pudo crear la cuenta: ${createError.code}`);
      }
      process.exit(2);
    }
  } else {
    console.error(`No se pudo iniciar sesión: ${error.code}`);
    process.exit(2);
  }
}
console.log(`${created ? 'Cuenta creada' : 'Cuenta existente'}: ${user.email} (uid ${user.uid})`);

const report = { tasksWritten: 0, tasksSkipped: 0, logsWritten: 0, logsSkipped: 0, profile: '' };
const stamp = scenario.updatedAtMs;

for (const { id, data } of scenario.tasks) {
  if (!id.startsWith(scenario.idPrefix)) throw new Error(`id fuera del escenario: ${id}`);
  const ref = doc(db, 'users', user.uid, 'tasks', id);
  const current = await getDoc(ref);
  // Si el usuario editó o borró la tarea después de la carga, se respeta.
  if (current.exists() && (current.data().updatedAtMs ?? 0) > stamp) {
    report.tasksSkipped++;
    continue;
  }
  await setDoc(ref, { ...data, id, updatedAtMs: stamp, deletedAtMs: null, syncedAt: serverTimestamp() });
  report.tasksWritten++;
}

for (const log of scenario.dailyLogs) {
  const ref = doc(db, 'users', user.uid, 'dailyLogs', log.dateKey);
  if ((await getDoc(ref)).exists()) {
    report.logsSkipped++;
    continue;
  }
  await setDoc(ref, { ...log, updatedAtMs: stamp, syncedAt: serverTimestamp() });
  report.logsWritten++;
}

const userRef = doc(db, 'users', user.uid);
const userDoc = await getDoc(userRef);
if (userDoc.exists() && userDoc.data().profile) {
  report.profile = 'se conservó el perfil existente';
} else {
  await setDoc(userRef, {
    profile: scenario.profile,
    profileUpdatedAtMs: stamp,
    schemaVersion: 1,
    syncedAt: serverTimestamp(),
  });
  report.profile = 'perfil del escenario cargado';
}

const stored = await getDocs(collection(db, 'users', user.uid, 'tasks'));
report.scenarioDocuments = stored.docs.filter((item) => item.id.startsWith(scenario.idPrefix)).length;
report.totalDocuments = stored.size;
console.log(JSON.stringify(report, null, 2));
process.exit(0);
