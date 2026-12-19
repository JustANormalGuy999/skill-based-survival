// Top 20 leaderboard: global through Supabase when config.js is filled in,
// otherwise stored on this device.
(() => {
  const { supabaseUrl, supabaseKey } = window.CONFIG || {};
  const online = Boolean(supabaseUrl && supabaseKey);
  const LOCAL_KEY = "sbs.localScores";

  async function rpc(fn, body) {
    const headers = { apikey: supabaseKey, "Content-Type": "application/json" };
    // Legacy anon keys are JWTs and also go in Authorization; publishable keys do not.
    if (supabaseKey.startsWith("eyJ")) headers.Authorization = `Bearer ${supabaseKey}`;
    const res = await fetch(`${supabaseUrl.replace(/\/$/, "")}/rest/v1/rpc/${fn}`, {
      method: "POST",
      headers,
      body: JSON.stringify(body || {}),
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) {
      const info = await res.json().catch(() => ({}));
      throw new Error(info.message || `Leaderboard error ${res.status}`);
    }
    return res.json();
  }

  const readLocal = () => {
    try { return JSON.parse(localStorage.getItem(LOCAL_KEY)) || []; } catch { return []; }
  };

  // Saves name, look and best time. Returns the player's global rank, or null.
  // claim: also save with no time yet, to reserve the name.
  // Throws "name taken" if another player has the name.
  async function save(player, claim = false) {
    const { id, secret, name, color, hat, trail, best } = player;
    if (!(best > 0) && !(claim && online)) return null;
    if (online) {
      return rpc("save_player", {
        p_id: id, p_secret: secret, p_name: name,
        p_color: color, p_hat: hat, p_trail: trail, p_best: best,
      });
    }
    const rows = readLocal().filter((r) => r.id !== id);
    rows.push({ id, name, color, hat, trail, best });
    rows.sort((a, b) => b.best - a.best);
    localStorage.setItem(LOCAL_KEY, JSON.stringify(rows.slice(0, 20)));
    return null;
  }

  async function top() {
    return online ? rpc("top_players") : readLocal();
  }

  async function isAdmin({ id, secret }) {
    return online && (await rpc("is_admin", { p_id: id, p_secret: secret })) === true;
  }

  window.Leaderboard = { online, save, top, isAdmin };
})();
