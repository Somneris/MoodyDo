// Cada 5 minutos envía los avisos que ya tocan.
import { getStore } from '@netlify/blobs';
import webpush from 'web-push';
import { deliver } from '../lib/avisos.mjs';

export default async () => {
  const { VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, URL: site } = process.env;
  if (!VAPID_PUBLIC_KEY || !VAPID_PRIVATE_KEY) return;
  webpush.setVapidDetails(site, VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY);
  const sent = await deliver({
    data: getStore({ name: 'avisos', consistency: 'strong' }),
    mark: getStore({ name: 'avisos-enviados', consistency: 'strong' }),
    send: (subscription, payload) => webpush.sendNotification(subscription, payload, { TTL: 3600, urgency: 'high' }),
    now: Date.now(),
  });
  console.log(`Avisos enviados: ${sent}`);
};

export const config = { schedule: '*/5 * * * *' };
