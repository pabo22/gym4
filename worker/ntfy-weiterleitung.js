// Weiterleitung Gym-App → ntfy.sh (Cloudflare Worker)
//
// Seit dem 16.12.2026 nimmt ntfy.sh keine Nachrichten mehr an, die eine Webseite direkt aus dem
// Browser schickt. Von Servern aus geht es weiterhin. Dieser Worker ist so ein Server: Die Gym-App
// schickt ihm "Pause vorbei planen" oder "geplante Nachricht löschen", er reicht das an ntfy.sh weiter.
//
// Er kann nur eines: die Nachricht "⏱ Pause vorbei" an deinen Kanal schicken oder wieder löschen.
// Ohne den richtigen Schlüssel macht er gar nichts.
//
// Einstellungen im Cloudflare-Dashboard (Worker → Einstellungen → Variablen und geheime Schlüssel):
//   TOPIC   Text     dein ntfy-Kanal, z. B. gym-pause-ft6455
//   KEY     Secret   ein langer, zufälliger Schlüssel; derselbe kommt in die Gym-App
//   ORIGIN  Text     optional: Adresse der Web-App, Standard https://pabo22.github.io

const NTFY = 'https://ntfy.sh';
const SID_RE = /^[-_A-Za-z0-9]{1,64}$/;

export default {
  async fetch(request, env) {
    const allowed = env.ORIGIN || 'https://pabo22.github.io';
    const cors = {
      'Access-Control-Allow-Origin': allowed,
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
      'Access-Control-Max-Age': '86400',
      'Vary': 'Origin',
    };
    const reply = (status, data) =>
      new Response(JSON.stringify(data), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });

    const url = new URL(request.url);
    const action = url.pathname.replace(/^\/+|\/+$/g, '');

    // Lebenszeichen, ohne Schlüssel: zeigt nur, ob der Worker läuft und eingerichtet ist
    if (request.method === 'GET' && action === '') {
      return reply(200, { ok: true, topic: !!env.TOPIC, key: !!env.KEY });
    }
    if (request.method !== 'POST') return reply(405, { ok: false, error: 'method' });
    if (!env.TOPIC || !env.KEY) return reply(500, { ok: false, error: 'setup' });

    let data;
    try { data = await request.json(); } catch (_) { return reply(400, { ok: false, error: 'json' }); }
    if (!data || typeof data.key !== 'string' || !sameText(data.key, env.KEY)) {
      return reply(403, { ok: false, error: 'key' });
    }

    const topic = encodeURIComponent(env.TOPIC);

    // Verbindung vom Worker zu ntfy.sh prüfen
    if (action === 'check') {
      const r = await fetch(`${NTFY}/v1/health`);
      return reply(r.ok ? 200 : 502, { ok: r.ok, ntfy: r.status });
    }

    if (typeof data.sid !== 'string' || !SID_RE.test(data.sid)) return reply(400, { ok: false, error: 'sid' });

    // "⏱ Pause vorbei" senden, sofort oder mit Verzögerung (10 Sekunden bis 1 Tag)
    if (action === 'send') {
      const q = new URLSearchParams({ title: 'Pause vorbei', tags: 'stopwatch', priority: '4' });
      if (data.delay !== undefined) {
        const d = Number(data.delay);
        if (!Number.isInteger(d) || d < 10 || d > 86400) return reply(400, { ok: false, error: 'delay' });
        q.set('delay', `${d}s`);
      }
      if (data.quiet === true) q.set('firebase', 'no'); // für "Verbindung prüfen": kein Banner aufs Handy
      // Unsichtbarer Text, damit ntfy nicht "triggered" einsetzt; sichtbar bleibt nur der Titel
      const r = await fetch(`${NTFY}/${topic}/${data.sid}?${q}`, { method: 'POST', body: '\u200B' });
      return reply(r.ok ? 200 : 502, { ok: r.ok, ntfy: r.status });
    }

    // Geplante Nachricht löschen (z. B. wenn der Timer neu gestartet wird)
    if (action === 'delete') {
      const r = await fetch(`${NTFY}/${topic}/${data.sid}`, { method: 'DELETE' });
      return reply(r.ok ? 200 : 502, { ok: r.ok, ntfy: r.status });
    }

    return reply(404, { ok: false, error: 'action' });
  },
};

// Vergleich in konstanter Zeit
function sameText(a, b) {
  if (a.length !== b.length) return false;
  let x = 0;
  for (let i = 0; i < a.length; i++) x |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return x === 0;
}
