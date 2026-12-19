// Online features: admin effects, chat, announcements, live watching and the admin panel.
(() => {
  const { rpc, online } = window.Leaderboard;
  const Game = window.Game;
  if (!online) return;
  const $ = (id) => document.getElementById(id);
  const me = () => ({ p_id: Game.profile.id, p_secret: Game.profile.secret });
  const el = (tag, className, text) => {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text != null) node.textContent = text;
    return node;
  };
  const button = (label, onClick, className) => {
    const b = el("button", className, label);
    b.type = "button";
    b.addEventListener("click", () => { b.blur(); onClick(); });
    return b;
  };

  let lastMessage = 0, first = true, busy = false, isAdmin = false, chatOpen = false;
  const messages = new Map();

  // ---------- heartbeat ----------
  async function ping() {
    if (busy) return;
    busy = true;
    const p = Game.profile, run = Game.run();
    try {
      const r = await rpc("ping", {
        ...me(), p_name: p.name, p_color: p.color, p_hat: p.hat, p_trail: p.trail,
        p_playing: run.playing, p_time: Math.round(run.time * 100) / 100, p_after: lastMessage,
      });
      isAdmin = r.admin;
      $("adminButton").classList.toggle("hidden", !isAdmin);
      $("chatButton").classList.remove("hidden");
      $("banned").classList.toggle("hidden", !r.banned);
      Game.update(r);
      r.messages.forEach(receive);
      first = false;
      setWatching(r.watch && !r.banned);
      if (!$("admin").classList.contains("hidden")) refreshAdmin();
    } catch (error) {
      if (error.message === "name taken" || error.message === "name not allowed") Game.newName();
    } finally {
      busy = false;
    }
  }

  function receive(m) {
    lastMessage = Math.max(lastMessage, m.id);
    if (m.kind === "broadcast" || m.kind === "shoutout") {
      if (m.age < 15 && !messages.has(m.id)) banner(m);
      messages.set(m.id, m);
      return;
    }
    if (messages.has(m.id)) return;
    messages.set(m.id, m);
    if (!first && !chatOpen) toast(`${m.kind === "private" ? "🔒 " : ""}${m.sender_name}: ${m.body}`);
    renderChat();
  }

  let bannerTimer;
  // broadcasts show who sent them with their avatar; shoutouts show the name only
  function banner(m) {
    const b = $("banner");
    b.textContent = "";
    b.className = m.kind;
    if (m.kind === "shoutout") {
      b.append(el("small", "", `${m.sender_name} says`), el("div", "", `📣 SHOUTOUT TO ${m.body}! 📣`));
    } else {
      if (m.color) {
        const face = el("canvas");
        face.width = face.height = 144;
        const c = face.getContext("2d");
        c.scale(2, 2);
        window.Cosmetics.drawAvatar(c, 36, 44, 34, m, { t: 1 });
        b.append(face);
      }
      const words = el("div");
      words.append(el("small", "", m.sender_name), el("div", "", m.body));
      b.append(words);
    }
    clearTimeout(bannerTimer);
    bannerTimer = setTimeout(() => (b.className = "hidden"), 6000);
  }
  function toast(text) {
    const t = el("div", "toast", text);
    $("toasts").append(t);
    while ($("toasts").children.length > 4) $("toasts").firstChild.remove();
    setTimeout(() => t.remove(), 6000);
  }

  // ---------- chat ----------
  const chatMessages = () => [...messages.values()].filter((m) => m.kind === "chat" || m.kind === "private");
  function renderChat() {
    const list = $("chatList");
    list.textContent = "";
    for (const m of chatMessages().slice(-40)) {
      const line = el("div", m.kind === "private" ? "line private" : "line");
      line.append(el("b", "", (m.kind === "private" ? "🔒 " : "") + m.sender_name + ": "), m.body);
      list.append(line);
    }
    list.scrollTop = list.scrollHeight;
  }
  function setChat(open) {
    chatOpen = open;
    $("chat").classList.toggle("hidden", !open);
    if (open) { $("toasts").textContent = ""; renderChat(); $("chatInput").focus(); }
  }
  const errorText = {
    muted: "You are muted.", banned: "You are banned.", blocked: "The filter blocked that message.",
    "too fast": "Slow down a little.", "bad length": "Keep it under 120 letters.",
  };
  $("chatForm").addEventListener("submit", async (event) => {
    event.preventDefault();
    const input = $("chatInput"), text = input.value.trim();
    if (!text) return;
    try {
      await rpc("send_chat", { ...me(), p_body: text, p_private: $("chatPrivate").checked });
      input.value = "";
      $("chatNote").textContent = "";
      ping();
    } catch (error) {
      $("chatNote").textContent = errorText[error.message] || "Could not send.";
    }
  });
  $("chatButton").addEventListener("click", () => setChat(!chatOpen));
  $("chatClose").addEventListener("click", () => setChat(false));
  // chat is for between runs, so it closes when a run starts
  Game.onStart = () => setChat(false);

  // ---------- watching the admin ----------
  let watching = false, seq = 0, queue = [], host = null;
  function setWatching(on) {
    if (on === watching) return;
    watching = on;
    queue = [];
    host = null;
    if (on) { setChat(false); pull(); }
    else Game.watch(null);
  }
  async function pull() {
    if (!watching) return;
    try {
      const s = await rpc("stream_get");
      if (!watching) return;
      if (!s) return setWatching(false);
      host = s;
      if (s.seq !== seq) { seq = s.seq; queue.push(...s.frames); }
    } catch { /* try again */ }
    setTimeout(pull, 450);
  }
  setInterval(() => {
    if (!watching || !host || !queue.length) return;
    if (queue.length > 24) queue.splice(0, queue.length - 16);  // fell behind: catch up
    Game.watch(queue.shift(), host);
  }, 1000 / 16);

  // ---------- sharing my run (admin) ----------
  let sharing = false, pushing = false;
  async function push() {
    if (!sharing || pushing) return;
    pushing = true;
    try { await rpc("stream_push", { ...me(), p_live: true, p_frames: Game.takeFrames() }); }
    catch { /* the next push will retry */ }
    pushing = false;
  }
  async function setSharing(on) {
    sharing = on;
    Game.record(on);
    $("stopSharing").classList.toggle("hidden", !on);
    if (!on) await rpc("stream_push", { ...me(), p_live: false, p_frames: [] }).catch(() => {});
    renderTools();
  }
  setInterval(push, 500);
  $("stopSharing").addEventListener("click", () => { $("stopSharing").blur(); setSharing(false); });

  // ---------- admin panel ----------
  const TROLLS = [
    ["fast", "2x laser speed"], ["halfspeed", "Half movement"], ["nodash", "Disable dash"], ["nolasers", "Delete lasers"],
    ["endrun", "End runs"], ["lowgrav", "Low gravity"], ["bouncy", "Super bounce"], ["flip", "Flip controls"],
    ["upsidedown", "Upside down"], ["blackout", "Blackout"], ["fake", "Fake lasers"], ["tiny", "Tiny square"],
    ["giant", "Giant square"], ["disco", "Disco"],
  ];
  const GIFTS = [["wings", "Golden Wings"], ["jester", "Jester Hat"], ["vip", "VIP Shades"],
    ["tiara", "Diamond Tiara"], ["galaxy", "Galaxy color"], ["confetti", "Confetti trail"]];
  let players = [], target = "", tab = "troll", loading = false;

  async function act(action, value = null, seconds = 0, who = target) {
    try {
      await rpc("admin_action", { ...me(), p_action: action, p_target: who || null, p_value: value, p_seconds: seconds });
      $("adminNote").textContent = "Done.";
    } catch (error) {
      $("adminNote").textContent = "Failed: " + error.message;
    }
    refreshAdmin();
    ping();
  }
  const needPlayer = (fn) => () => (target ? fn() : ($("adminNote").textContent = "Pick a player in Target first."));
  const sure = (question, fn) => () => { if (confirm(question)) fn(); };

  async function refreshAdmin() {
    if (loading || !isAdmin) return;
    loading = true;
    try { players = await rpc("admin_players", me()); renderTargets(); renderList(); }
    catch { $("adminNote").textContent = "Could not load players."; }
    finally { loading = false; }
  }
  function renderTargets() {
    const select = $("adminTarget");
    if (document.activeElement === select) return;
    select.textContent = "";
    select.append(new Option("Everyone", ""));
    for (const p of players) {
      const where = p.online ? (p.playing ? `playing ${Number(p.run_time).toFixed(0)}s` : "online") : "offline";
      select.append(new Option(`${p.name} (${where})${p.banned ? " BANNED" : ""}${p.muted ? " muted" : ""}`, p.id));
    }
    select.value = target;
    if (select.value !== target) target = select.value = "";
  }
  function renderList() {
    const list = $("adminList");
    list.textContent = "";
    if (tab === "players") {
      list.append(el("b", "", "Online now"));
      for (const p of players.filter((x) => x.online)) {
        list.append(el("div", "line", `${p.name}: ${p.playing ? "playing, " + Number(p.run_time).toFixed(1) + "s" : "in menu"}`));
      }
    } else if (tab === "chat") {
      for (const m of chatMessages().slice(-40).reverse()) {
        const line = el("div", "line");
        line.append(
          button("Delete", () => { messages.delete(m.id); renderChat(); act("delete_message", String(m.id)); }, "small"),
          button("Mute", () => act("mute", null, 0, m.sender), "small"),
          button("Ban", sure(`Ban ${m.sender_name}?`, () => act("ban", null, 0, m.sender)), "small"),
          el("b", "", ` ${m.kind === "private" ? "🔒 " : ""}${m.sender_name}: `), m.body);
        list.append(line);
      }
    }
  }

  function renderTools() {
    const tools = $("adminTools");
    tools.textContent = "";
    for (const b of $("adminTabs").children) b.classList.toggle("on", b.dataset.admin === tab);
    if (tab === "troll") {
      const seconds = el("select");
      [[10, "10 seconds"], [30, "30 seconds"], [60, "1 minute"], [300, "5 minutes"]].forEach(([v, t]) => seconds.append(new Option(t, v)));
      seconds.value = "30";
      tools.append(seconds,
        ...TROLLS.map(([kind, label]) => button(label, () => act("effect", kind, kind === "endrun" ? 5 : Number(seconds.value)))),
        button("EVENT: Double Laser Hour", sure("Start an hour of double lasers for everyone?", () => act("effect", "double", 3600, ""))),
        button(sharing ? "Stop making them watch me" : "MAKE EVERYONE WATCH ME", () => setSharing(!sharing), sharing ? "stop" : ""),
        button("Stop all effects", () => act("clear_effects"), "stop"));
    } else if (tab === "players") {
      tools.append(
        button("Shoutout", needPlayer(() => act("shoutout"))),
        button("Rename", needPlayer(() => {
          const name = prompt("New name for this player (up to 16 letters):");
          if (name && name.trim()) act("rename", name.trim().slice(0, 16));
        })),
        button("Delete their time", needPlayer(sure("Delete this player's time?", () => act("delete_time")))),
        button("Mute", needPlayer(() => act("mute"))),
        button("Unmute", needPlayer(() => act("unmute"))),
        button("Ban", needPlayer(sure("Ban this player?", () => act("ban"))), "stop"),
        button("Unban", needPlayer(() => act("unban"))),
        button("RESET LEADERBOARD", sure("Erase EVERY time on the leaderboard? This cannot be undone.", () => act("reset_board")), "stop"));
    } else if (tab === "gifts") {
      for (const [id, label] of GIFTS) {
        tools.append(button("Give " + label, needPlayer(() => act("gift", id))), button("Take " + label, needPlayer(() => act("ungift", id))));
      }
    } else {
      const input = el("input");
      input.maxLength = 120;
      input.placeholder = "Type message here";
      tools.append(input, button("Broadcast", () => {
        if (input.value.trim()) { act("broadcast", input.value.trim()); input.value = ""; }
      }));
    }
    renderList();
  }
  $("adminTarget").addEventListener("change", (e) => { target = e.target.value; e.target.blur(); });
  for (const b of $("adminTabs").children) b.addEventListener("click", () => { tab = b.dataset.admin; renderTools(); });
  $("adminButton").addEventListener("click", () => { renderTools(); refreshAdmin(); });

  setInterval(() => { if (!document.hidden) ping(); }, 2000);
  ping();
})();
