(() => {
  const { sets, find, describe, isUnlocked, drawAvatar, drawTrail } = window.Cosmetics;
  const Board = window.Leaderboard;
  const $ = (id) => document.getElementById(id);

  const W = 960, H = 600;
  const BASE_SIZE = 34;
  let SIZE = BASE_SIZE, HALF = SIZE / 2;  // admin effects can shrink or grow the cube
  const GRAVITY = 2000, JUMP = 760, SPEED = 300;
  const DASH_SPEED = 1000, DASH_TIME = 0.14, DASH_COOLDOWN = 0.8;
  const DASH_SAFE = 0.25;     // invulnerable time: long enough to outlast one strike
  const BEAM = 34;            // laser width
  const STRIKE = 0.22;        // how long a laser stays deadly
  const PLATFORMS = [
    { x: 90, y: 440, w: 230 },   // left
    { x: 385, y: 340, w: 190 },  // middle, raised
    { x: 640, y: 440, w: 230 },  // right
  ];
  const GROUND = { x: -20, y: 540, w: W + 40 };
  const SURFACES = [GROUND, ...PLATFORMS];

  // ---------- saved profile ----------
  const uid = () => (crypto.randomUUID ? crypto.randomUUID() :
    "xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx".replace(/x/g, () => (Math.random() * 16 | 0).toString(16)));

  function loadProfile() {
    let saved = {};
    try { saved = JSON.parse(localStorage.getItem("sbs.profile")) || {}; } catch { /* start fresh */ }
    return {
      id: uid(), secret: uid(),
      name: "Player" + Math.floor(1000 + Math.random() * 9000),
      color: "blue", hat: "none", trail: "none",
      ...saved,
      stats: { runs: 0, best: 0, total: 0, jumps: 0, close: 0, bestRank: null, gifts: [], ...saved.stats },
    };
  }
  const profile = loadProfile();
  const persist = () => localStorage.setItem("sbs.profile", JSON.stringify(profile));
  // take off anything this player has not earned
  for (const kind of ["color", "hat", "trail"]) {
    if (!isUnlocked(find(kind, profile[kind]), profile.stats)) profile[kind] = sets[kind][0].id;
  }
  persist();

  const randomName = () => "Player" + Math.floor(100000 + Math.random() * 900000);

  async function sync() {
    let rank;
    try {
      rank = await Board.save({ ...profile, best: profile.stats.best });
    } catch (e) {
      if (e.message !== "name taken" && e.message !== "name not allowed") throw e;
      // the name can't be used: take a free one so the time still counts
      profile.name = randomName();
      persist();
      $("nameInput").value = profile.name;
      $("nameNote").textContent = `Your old name can't be used, so you are now ${profile.name}.`;
      rank = await Board.save({ ...profile, best: profile.stats.best });
    }
    if (rank != null) {
      const s = profile.stats;
      s.bestRank = s.bestRank == null ? rank : Math.min(s.bestRank, rank);
      persist();
    }
    return rank;
  }

  // ---------- canvas & layout ----------
  const canvas = $("game");
  const ctx = canvas.getContext("2d");
  const dpr = Math.min(window.devicePixelRatio || 1, 2);

  function sizeCanvas(el, w, h) {
    el.width = w * dpr; el.height = h * dpr;
    el.getContext("2d").setTransform(dpr, 0, 0, dpr, 0, 0);
  }
  sizeCanvas(canvas, W, H);
  sizeCanvas($("menuAvatar"), 128, 128);
  sizeCanvas($("lockerAvatar"), 220, 220);

  function fit() {
    const scale = Math.min(innerWidth / W, innerHeight / H);
    $("stage").style.transform = `translate(-50%, -50%) scale(${scale})`;
  }
  addEventListener("resize", fit);
  fit();

  // ---------- input ----------
  const keys = { left: false, right: false, jump: false };
  const keyMap = { ArrowLeft: "left", KeyA: "left", ArrowRight: "right", KeyD: "right", ArrowUp: "jump", KeyW: "jump", Space: "jump" };
  function press(k) {
    if (k === "jump" && !keys.jump) player.buffer = 0.12;
    keys[k] = true;
  }
  // effects sent by an admin; a run touched by any of them does not count
  const effects = new Map();   // kind -> time it ends
  const has = (kind) => effects.get(kind) > performance.now();
  let tainted = false, banned = false, statsAtStart = null;
  const seenEnds = new Set();
  // live watching: frames recorded for others, or the frame we are being shown
  let recording = false, recorded = [], recordIn = 0, watched = null, watchedTrail = [], beforeWatch = "menu";

  function dash() {
    if (state !== "play" || player.cooldown > 0 || has("nodash")) return;
    const held = (keys.right ? 1 : 0) - (keys.left ? 1 : 0);
    if (held) player.facing = held;
    player.dashing = DASH_TIME;
    player.safe = DASH_SAFE;
    player.cooldown = DASH_COOLDOWN;
    player.squash = 0.25;
  }
  canvas.addEventListener("pointerdown", (e) => { if (e.pointerType === "mouse" && e.button === 0) dash(); });
  addEventListener("keydown", (e) => {
    if (e.target.tagName === "INPUT") {
      if (e.key === "Enter") e.target.blur();
      return;
    }
    if (e.code === "Escape") {
      if (state === "play") setState("pause");
      else if (state === "pause") setState("play");
      else if (state === "locker" || state === "board" || state === "admin") setState(returnTo);
      return;
    }
    if ((e.code === "ShiftLeft" || e.code === "ShiftRight") && !e.repeat) dash();
    const k = keyMap[e.code];
    if (k && (state === "play" || state === "dying")) { e.preventDefault(); press(k); }
    else if (e.code === "Space" && !e.repeat && (state === "over" || state === "menu")) { e.preventDefault(); start(); }
  });
  addEventListener("keyup", (e) => { const k = keyMap[e.code]; if (k) keys[k] = false; });
  const releaseAll = () => { keys.left = keys.right = keys.jump = false; };
  addEventListener("blur", () => { releaseAll(); if (state === "play") setState("pause"); });

  const isTouch = matchMedia("(pointer: coarse)").matches;
  for (const btn of $("touch").children) {
    const k = btn.dataset.key;
    btn.addEventListener("pointerdown", (e) => { e.preventDefault(); if (k === "dash") dash(); else press(k); });
    for (const ev of ["pointerup", "pointercancel", "pointerleave"]) btn.addEventListener(ev, () => (keys[k] = false));
  }

  // ---------- game state ----------
  let state = "menu", returnTo = "menu";
  let time = 0, clock = 0, spawnIn = 0, deathTimer = 0, shake = 0;
  let lasers = [], trail = [], particles = [];
  let ownedAtStart = new Set();
  const player = {};

  function resetPlayer() {
    Object.assign(player, {
      x: W / 2, y: GROUND.y - HALF,
      vx: 0, vy: 0, grounded: true, coyote: 0, buffer: 0, squash: 0, dead: false,
      facing: 1, dashing: 0, safe: 0, cooldown: 0,
    });
  }
  resetPlayer();

  const screens = ["menu", "over", "pause", "locker", "board", "admin"];
  function setState(next) {
    state = next;
    for (const s of screens) $(s).classList.toggle("hidden", s !== next);
    const playing = next === "play" || next === "dying" || next === "pause";
    $("hud").classList.toggle("hidden", !playing);
    $("touch").classList.toggle("hidden", !(isTouch && (next === "play" || next === "dying")));
    if (next === "menu") $("nameInput").value = profile.name;
    if (next !== "play") releaseAll();
    if (document.activeElement && document.activeElement.tagName === "BUTTON") document.activeElement.blur();
  }

  function start() {
    if (banned) return;
    window.Game.onStart?.();
    tainted = false;
    statsAtStart = { jumps: profile.stats.jumps, close: profile.stats.close };
    SIZE = BASE_SIZE; HALF = SIZE / 2;
    time = 0; spawnIn = 0.5; shake = 0;
    lasers = []; trail = []; particles = [];
    releaseAll();
    resetPlayer();
    ownedAtStart = unlockedItems();
    $("bestHud").textContent = `Best ${profile.stats.best.toFixed(2)}s`;
    $("timer").textContent = "0.00";
    setState("play");
  }

  // ---------- lasers ----------
  // A laser is an endless line through (x, y) at angle a.
  function spawnLaser(fake = false) {
    const roll = Math.random();
    const type = roll < 0.36 ? "h" : roll < 0.7 ? "v" : "d";
    const aimed = Math.random() < 0.75;
    const rand = (a, b) => a + Math.random() * (b - a);
    const tx = aimed ? player.x + rand(-30, 30) : rand(110, 850);
    const ty = aimed ? player.y + rand(-20, 20) : rand(230, 520);
    const a = type === "h" ? 0 : type === "v" ? Math.PI / 2 :
      (Math.random() < 0.5 ? 1 : -1) * rand(0.6, 0.95);
    const warn = Math.max(0.4, 0.7 - time * 0.005);
    lasers.push({ x: tx, y: ty, a, age: 0, warn, closest: Infinity, scored: false, fake });
  }

  // Gap between the beam's edge and the cube's edge. Negative means they overlap.
  function clearance(l) {
    const nx = -Math.sin(l.a), ny = Math.cos(l.a);
    const dist = Math.abs((player.x - l.x) * nx + (player.y - l.y) * ny);
    // Hitbox is slightly smaller than the cube so grazes feel fair.
    const reach = (HALF - 3) * (Math.abs(nx) + Math.abs(ny));
    return dist - BEAM / 2 + 3 - reach;
  }

  // ---------- update ----------
  function update(dt) {
    clock += dt;
    recordIn -= dt;
    if (recording && recordIn <= 0) {
      recordIn = 1 / 16;
      recorded.push(snapshot());
      if (recorded.length > 24) recorded.shift();
    }
    shake = Math.max(0, shake - dt * 30);
    for (const p of particles) { p.x += p.vx * dt; p.y += p.vy * dt; p.vy += 900 * dt; p.life -= dt; }
    particles = particles.filter((p) => p.life > 0);

    if (state === "dying") {
      deathTimer -= dt;
      for (const l of lasers) l.age += dt;
      if (deathTimer <= 0) finish();
      return;
    }
    if (state !== "play") return;

    if ([...effects.keys()].some(has)) tainted = true;
    const size = BASE_SIZE * (has("tiny") ? 0.55 : has("giant") ? 1.8 : 1);
    if (size !== SIZE) {
      player.y += (SIZE - size) / 2;  // keep the feet where they are
      SIZE = size; HALF = size / 2;
    }
    const laserRate = has("fast") ? 2 : 1;

    time += dt;
    $("timer").textContent = time.toFixed(2);

    // movement
    const move = (keys.right ? 1 : 0) - (keys.left ? 1 : 0);
    if (move && player.dashing <= 0) player.facing = move;
    player.cooldown -= dt;
    player.safe -= dt;
    const steer = has("flip") ? -move : move;
    if (player.dashing <= 0 && steer) player.facing = steer;
    player.vx = player.dashing > 0 ? player.facing * DASH_SPEED : steer * SPEED * (has("halfspeed") ? 0.5 : 1);
    player.buffer -= dt;
    player.coyote = player.grounded ? 0.09 : player.coyote - dt;
    if (player.buffer > 0 && player.coyote > 0) {
      player.vy = -JUMP * (has("bouncy") ? 1.3 : 1);
      player.buffer = player.coyote = 0;
      player.grounded = false;
      player.squash = -0.2;
      profile.stats.jumps++;
    }
    // letting go early gives a shorter hop
    const g = (player.vy < 0 && !keys.jump ? GRAVITY * 2.2 : GRAVITY) * (has("lowgrav") ? 0.45 : 1);
    player.vy = Math.min(player.vy + g * dt, 1100);
    // a dash flies flat: no rising or falling until it ends
    if (player.dashing > 0) { player.dashing -= dt; player.vy = 0; }

    const prevBottom = player.y + HALF;
    player.x = Math.max(HALF, Math.min(W - HALF, player.x + player.vx * dt));
    player.y += player.vy * dt;
    const wasGrounded = player.grounded;
    player.grounded = false;
    for (const p of SURFACES) {
      const overX = player.x + HALF > p.x && player.x - HALF < p.x + p.w;
      if (overX && player.vy >= 0 && prevBottom <= p.y + 0.5 && player.y + HALF >= p.y) {
        player.y = p.y - HALF;
        player.vy = 0;
        player.grounded = true;
        if (!wasGrounded) player.squash = 0.22;
      }
    }
    player.squash *= Math.pow(0.001, dt);

    trail.push({ x: player.x, y: player.y });
    if (trail.length > 30) trail.shift();

    // lasers
    spawnIn -= dt * laserRate;
    if (has("nolasers")) lasers = [];
    else if (spawnIn <= 0) {
      spawnLaser();
      if (has("double")) spawnLaser();
      if (has("fake")) { spawnLaser(true); spawnLaser(true); }
      // after 8 seconds, lasers sometimes come in pairs
      if (time > 8 && Math.random() < Math.min(0.5, time / 80)) spawnLaser();
      spawnIn = Math.max(0.3, 0.9 * Math.exp(-time / 40));
    }
    for (const l of lasers) {
      l.age += dt * laserRate;
      if (l.age < l.warn || l.fake) continue;
      if (l.age - dt < l.warn) shake = 5;
      if (l.age < l.warn + STRIKE) {
        if (player.safe > 0) continue;
        const c = clearance(l);
        if (c < 0) return die();
        l.closest = Math.min(l.closest, c);
      } else if (!l.scored) {
        l.scored = true;
        if (l.closest < 14) profile.stats.close++;
      }
    }
    lasers = lasers.filter((l) => l.age < (l.fake ? l.warn : l.warn + STRIKE + 0.15));
  }

  function die() {
    player.dead = true;
    deathTimer = 0.9;
    shake = 14;
    for (let i = 0; i < 40; i++) {
      const a = Math.random() * Math.PI * 2, s = 80 + Math.random() * 320;
      particles.push({ x: player.x, y: player.y, vx: Math.cos(a) * s, vy: Math.sin(a) * s - 150, life: 0.4 + Math.random() * 0.6 });
    }
    setState("dying");
  }

  const allItems = () => Object.values(sets).flat();
  const unlockedItems = () => new Set(allItems().filter((i) => isUnlocked(i, profile.stats)));

  async function finish() {
    const s = profile.stats;
    const before = ownedAtStart;
    if (tainted) {
      // admin effects were on: nothing from this run counts
      Object.assign(s, statsAtStart);
      persist();
      $("finalTime").textContent = time.toFixed(2) + "s";
      $("finalNote").textContent = "Admin effects were on, so this run doesn't count.";
      $("unlocked").textContent = "";
      setState("over");
      return;
    }
    const newBest = time > s.best;
    s.runs++;
    s.total += time;
    s.best = Math.max(s.best, Math.round(time * 100) / 100);
    persist();

    const run = s.runs;
    const announce = () => {
      const fresh = allItems().filter((i) => isUnlocked(i, s) && !before.has(i));
      $("unlocked").textContent = fresh.length ? "Unlocked: " + fresh.map((i) => i.name).join(", ") : "";
    };
    $("finalTime").textContent = time.toFixed(2) + "s";
    $("finalNote").textContent = newBest ? "New personal best!" : `Best: ${s.best.toFixed(2)}s`;
    announce();
    setState("over");

    try {
      const rank = await sync();
      if (s.runs !== run) return;
      if (rank != null) $("finalNote").textContent += `  •  Global rank #${rank}`;
      announce();
    } catch {
      $("finalNote").textContent += "  •  Could not reach the leaderboard";
    }
  }

  // ---------- drawing ----------
  const stars = Array.from({ length: 90 }, () => ({ x: Math.random() * W, y: Math.random() * H, r: Math.random() * 1.4 + 0.3, p: Math.random() * 7 }));

  function drawBackground() {
    const g = ctx.createLinearGradient(0, 0, 0, H);
    g.addColorStop(0, "#0b2275");
    g.addColorStop(1, "#1d55c9");
    ctx.fillStyle = g;
    ctx.fillRect(-20, -20, W + 40, H + 40);
    if (has("disco")) {
      ctx.fillStyle = `hsla(${(clock * 240) % 360}, 90%, 55%, .4)`;
      ctx.fillRect(-20, -20, W + 40, H + 40);
    }
    ctx.strokeStyle = "rgba(150,190,255,.13)";
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let x = 0; x <= W; x += 48) { ctx.moveTo(x, 0); ctx.lineTo(x, H); }
    for (let y = 0; y <= H; y += 48) { ctx.moveTo(0, y); ctx.lineTo(W, y); }
    ctx.stroke();
    ctx.fillStyle = "#9fb8ff";
    for (const s of stars) {
      ctx.globalAlpha = 0.25 + 0.25 * Math.sin(clock * 1.5 + s.p);
      ctx.fillRect(s.x, s.y, s.r, s.r);
    }
    ctx.globalAlpha = 1;
  }

  function drawPlatforms() {
    ctx.fillStyle = "#081236";
    ctx.fillRect(GROUND.x, GROUND.y, GROUND.w, H - GROUND.y + 20);
    ctx.fillStyle = "#7fb0ff";
    ctx.fillRect(GROUND.x, GROUND.y, GROUND.w, 4);
    for (const p of PLATFORMS) {
      ctx.shadowColor = "#3d74ff";
      ctx.shadowBlur = 16;
      ctx.fillStyle = "#081236";
      ctx.beginPath(); ctx.roundRect(p.x, p.y, p.w, 22, 7); ctx.fill();
      ctx.shadowBlur = 0;
      ctx.fillStyle = "#5b92ff";
      ctx.fillRect(p.x + 6, p.y, p.w - 12, 4);
    }
  }

  function drawLaser(l) {
    const dx = Math.cos(l.a) * 1400, dy = Math.sin(l.a) * 1400;
    const line = (width, style) => {
      ctx.beginPath();
      ctx.moveTo(l.x - dx, l.y - dy);
      ctx.lineTo(l.x + dx, l.y + dy);
      ctx.lineWidth = width;
      ctx.strokeStyle = style;
      ctx.stroke();
    };
    if (l.age < l.warn) {
      // warning: flashes faster as the strike gets closer
      const k = l.age / l.warn;
      const on = Math.sin(k * k * 36) > -0.2;
      line(BEAM, `rgba(255,20,50,${on ? 0.5 : 0.22})`);
      line(3, `rgba(255,120,135,${on ? 1 : 0.6})`);
    } else {
      const out = Math.max(0, (l.age - l.warn - STRIKE) / 0.15);
      const w = BEAM * (1 - out);
      if (w <= 0) return;
      line(w + 18, "rgba(255,20,60,.22)");
      line(w, "#ff1f45");
      line(w * 0.55, "#ff7a8c");
      line(w * 0.22, "#fff");
    }
  }

  // Eyes watch the newest laser warning, otherwise the way the cube is moving.
  function faceOptions() {
    const threat = [...lasers].reverse().find((l) => l.age < l.warn + STRIKE);
    let lx = player.vx / SPEED, ly = player.vy / 700;
    if (threat) {
      const nx = -Math.sin(threat.a), ny = Math.cos(threat.a);
      const side = (threat.x - player.x) * nx + (threat.y - player.y) * ny < 0 ? -1 : 1;
      lx = nx * side; ly = ny * side;
    }
    return {
      t: clock,
      look: { x: Math.max(-1, Math.min(1, lx)), y: Math.max(-1, Math.min(1, ly)) },
      blink: clock % 3.4 < 0.12,
      scared: lasers.some((l) => l.age < l.warn && clearance(l) < 0),
      sx: 1 + player.squash * 0.6,
      sy: 1 - player.squash * 0.6,
    };
  }

  // what viewers need to draw this moment
  function snapshot() {
    const inRun = state === "play" || state === "dying";
    const round = (n) => Math.round(n * 100) / 100;
    return {
      in: inRun, x: round(player.x), y: round(player.y), size: SIZE, time: round(time), dead: player.dead,
      face: faceOptions(),
      lasers: inRun ? lasers.map((l) => ({ x: round(l.x), y: round(l.y), a: round(l.a), age: round(l.age), warn: round(l.warn) })) : [],
    };
  }

  function drawWatched({ frame, host }) {
    drawBackground();
    drawPlatforms();
    if (frame.in) {
      frame.lasers.filter((l) => l.age < l.warn).forEach(drawLaser);
      if (!frame.dead) {
        drawTrail(ctx, watchedTrail, frame.size, host, clock);
        drawAvatar(ctx, frame.x, frame.y + (frame.size / 2) * (1 - frame.face.sy), frame.size, host, frame.face);
      }
      frame.lasers.filter((l) => l.age >= l.warn).forEach(drawLaser);
    }
    ctx.textAlign = "center";
    ctx.fillStyle = "#fff";
    ctx.font = "800 46px 'Segoe UI', sans-serif";
    ctx.fillText(frame.in ? frame.time.toFixed(2) : "waiting for a run…", W / 2, 58);
    ctx.font = "700 18px 'Segoe UI', sans-serif";
    ctx.fillStyle = "#ff8a98";
    ctx.fillText(`🔴 LIVE: you are watching ${host.name}`, W / 2, H - 22);
  }

  function draw() {
    if (state === "watch") {
      canvas.style.transform = "";
      if (watched) drawWatched(watched);
      return;
    }
    ctx.save();
    if (shake > 0 && state !== "pause") ctx.translate((Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake);
    drawBackground();
    drawPlatforms();
    const inRun = state === "play" || state === "dying" || state === "pause";
    if (inRun) {
      lasers.filter((l) => l.age < l.warn).forEach(drawLaser);
      if (!player.dead) {
        drawTrail(ctx, trail, SIZE, profile, clock);
        // keep the feet on the ground while squashing
        const o = faceOptions();
        // see-through with a glowing ring while invulnerable
        if (player.safe > 0) {
          ctx.strokeStyle = "#8ff0ff";
          ctx.lineWidth = 3;
          ctx.beginPath(); ctx.arc(player.x, player.y, SIZE * 0.95, 0, Math.PI * 2); ctx.stroke();
          ctx.globalAlpha = 0.55;
        }
        drawAvatar(ctx, player.x, player.y + HALF * (1 - o.sy), SIZE, profile, o);
        ctx.globalAlpha = 1;
        // dash recharge bar under the cube
        if (player.cooldown > 0) {
          ctx.fillStyle = "rgba(0,0,30,.6)";
          ctx.fillRect(player.x - HALF, player.y + HALF + 7, SIZE, 4);
          ctx.fillStyle = "#8ff0ff";
          ctx.fillRect(player.x - HALF, player.y + HALF + 7, SIZE * (1 - player.cooldown / DASH_COOLDOWN), 4);
        }
      }
      lasers.filter((l) => l.age >= l.warn).forEach(drawLaser);
      if (has("blackout")) {
        const dark = ctx.createRadialGradient(player.x, player.y, 60, player.x, player.y, 150);
        dark.addColorStop(0, "rgba(0,0,8,0)");
        dark.addColorStop(1, "rgba(0,0,8,.98)");
        ctx.fillStyle = dark;
        ctx.fillRect(-20, -20, W + 40, H + 40);
      }
      ctx.fillStyle = find("color", profile.color).fill.replace("rainbow", "#fff");
      for (const p of particles) ctx.fillRect(p.x - 3, p.y - 3, 6, 6);
    }
    ctx.restore();
    canvas.style.transform = has("upsidedown") && state === "play" ? "rotate(180deg)" : "";
    const left = Math.ceil((effects.get("double") - performance.now()) / 1000);
    $("eventNote").textContent = left > 0 ? `⚡ DOUBLE LASERS ${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}` : "";
  }

  // ---------- menu & locker previews ----------
  function drawPreview(el, size, cube) {
    const c = el.getContext("2d");
    const w = el.width / dpr, h = el.height / dpr;
    c.clearRect(0, 0, w, h);
    const cx = w * (profile.trail === "none" ? 0.5 : 0.62), cy = h * 0.66 + Math.sin(clock * 2.5) * 3;
    const points = Array.from({ length: 30 }, (_, i) => ({
      x: cx - (29 - i) * w * 0.017,
      y: cy + Math.sin((29 - i) * 0.22 - clock * 0) * (29 - i) * 0.25,
    }));
    drawTrail(c, points, cube, profile, clock);
    drawAvatar(c, cx, cy, cube, profile, {
      t: clock,
      blink: clock % 3.4 < 0.12,
      look: { x: Math.sin(clock * 0.9), y: Math.sin(clock * 0.53) * 0.5 },
    });
  }

  // ---------- locker room ----------
  let tab = "color";

  function renderLocker() {
    $("lockerName").textContent = profile.name;
    for (const b of $("tabs").children) b.classList.toggle("on", b.dataset.tab === tab);
    const grid = $("items");
    grid.textContent = "";
    for (const it of sets[tab]) {
      const open = isUnlocked(it, profile.stats);
      const btn = document.createElement("button");
      btn.className = "item" + (profile[tab] === it.id ? " on" : "") + (open ? "" : " locked");
      const icon = document.createElement("canvas");
      sizeCanvas(icon, 96, 80);
      const look = { ...profile, [tab]: it.id };
      const c = icon.getContext("2d");
      if (tab === "trail") {
        const pts = Array.from({ length: 30 }, (_, i) => ({ x: 8 + i * 2.1, y: 46 }));
        drawTrail(c, pts, 26, look, 1);
        drawAvatar(c, 72, 46, 26, { ...look, hat: "none" }, { t: 1 });
      } else {
        drawAvatar(c, 48, 52, 36, tab === "color" ? { ...look, hat: "none" } : look, { t: 1 });
      }
      const label = document.createElement("span");
      label.textContent = it.name;
      const req = document.createElement("small");
      req.textContent = open ? (profile[tab] === it.id ? "Equipped" : "Unlocked") : "🔒 " + describe(it.unlock);
      btn.append(icon, label, req);
      btn.onclick = () => {
        if (!open) {
          const needsOnline = it.unlock[0] === "rank" && !Board.online;
          $("itemInfo").textContent = `${it.name}: ${describe(it.unlock)}.` + (needsOnline ? " Needs the global leaderboard to be set up." : "");
          return;
        }
        profile[tab] = it.id;
        persist();
        $("itemInfo").textContent = `${it.name} equipped.`;
        const scroll = grid.scrollTop;
        renderLocker();
        grid.scrollTop = scroll;
        queueSync();
      };
      grid.append(btn);
    }
  }

  // Send name and look changes to the leaderboard, a moment after the last change.
  let syncTimer = null, pending = Promise.resolve();
  function queueSync() {
    clearTimeout(syncTimer);
    syncTimer = setTimeout(flushSync, 600);
  }
  function flushSync() {
    if (syncTimer === null) return pending;
    clearTimeout(syncTimer);
    syncTimer = null;
    pending = sync().catch(() => {});
    return pending;
  }

  // ---------- leaderboard ----------
  let boardRequest = 0;
  async function renderBoard() {
    const request = ++boardRequest;
    const note = $("boardNote"), list = $("rows");
    list.textContent = "";
    note.textContent = "Loading…";
    let rows;
    try {
      await flushSync();
      rows = await Board.top();
    } catch {
      if (request === boardRequest) note.textContent = "Could not reach the leaderboard. Check your connection.";
      return;
    }
    if (request !== boardRequest) return;
    note.textContent = (Board.online ? "Global best survival times" : "This device only. See README.md to turn on the global leaderboard.") +
      (rows.length ? "" : " No times yet: go set one!");
    rows.slice(0, 20).forEach((r, i) => {
      const mine = r.id === profile.id;
      // your own row always shows your current name and look
      const who = mine ? profile : r;
      const row = document.createElement("div");
      row.className = "entry" + (mine ? " me" : "");
      const rank = document.createElement("b");
      rank.className = "rank";
      rank.textContent = "#" + (i + 1);
      const icon = document.createElement("canvas");
      sizeCanvas(icon, 48, 48);
      drawAvatar(icon.getContext("2d"), 24, 31, 24, who, { t: 1 });
      const name = document.createElement("span");
      name.textContent = (r.is_admin ? "👑 " : "") + who.name + (r.is_admin ? " [ADMIN]" : "") + (mine ? " (you)" : "");
      const t = document.createElement("span");
      t.className = "time";
      t.textContent = Number(r.best).toFixed(2) + "s";
      row.append(rank, icon, name, t);
      list.append(row);
    });
  }

  // ---------- buttons ----------
  document.addEventListener("click", (e) => {
    const t = e.target.closest("[data-action], [data-tab]");
    if (!t) return;
    if (t.dataset.tab) { tab = t.dataset.tab; renderLocker(); return; }
    const action = t.dataset.action;
    if (action === "play") start();
    else if (action === "resume") setState("play");
    else if (action === "menu") setState("menu");
    else if (action === "back") setState(returnTo);
    else if (action === "locker" || action === "board" || action === "admin") {
      returnTo = state;
      setState(action);
      if (action === "locker") renderLocker();
      else if (action === "board") renderBoard();
    }
  });

  // A new name is only kept once the leaderboard confirms nobody else has it.
  let nameRequest = 0;
  $("nameInput").addEventListener("change", async (e) => {
    const input = e.target, note = $("nameNote");
    const name = input.value.trim().slice(0, 16);
    const request = ++nameRequest;
    if (!name || name === profile.name) { input.value = profile.name; note.textContent = ""; return; }
    note.textContent = "Checking name…";
    try {
      await Board.save({ ...profile, name, best: profile.stats.best }, true);
    } catch (err) {
      if (request !== nameRequest) return;
      input.value = profile.name;
      note.textContent = err.message === "name taken" ? `"${name}" is taken. Try another.`
        : err.message === "name not allowed" ? "That name isn't allowed. Try another."
        : "Could not check that name. Try again.";
      return;
    }
    if (request !== nameRequest) return;
    profile.name = input.value = name;
    persist();
    note.textContent = "Name saved.";
  });

  // ---------- loop ----------
  const STEP = 1 / 120;
  let last = performance.now(), acc = 0;
  function frame(now) {
    acc += Math.min((now - last) / 1000, 0.1);
    last = now;
    while (acc >= STEP) {
      if (state !== "pause") update(STEP);
      acc -= STEP;
    }
    draw();
    if (state === "menu") drawPreview($("menuAvatar"), 128, 44);
    if (state === "locker") drawPreview($("lockerAvatar"), 220, 70);
    requestAnimationFrame(frame);
  }

  setState("menu");
  sync().catch(() => {});

  // what online.js is allowed to do with the game
  window.Game = {
    profile,
    onStart: null,
    run: () => ({ playing: state === "play", time: state === "play" ? time : 0 }),
    newName() {
      profile.name = randomName();
      persist();
      $("nameInput").value = profile.name;
    },
    update(r) {
      banned = r.banned;
      if (banned && (state === "play" || state === "pause")) setState("menu");
      profile.stats.gifts = r.admin ? ["wings", "jester", "vip", "tiara", "galaxy", "confetti"] : r.gifts;
      if (r.wipe > (profile.wipe || 0)) { profile.wipe = r.wipe; profile.stats.best = 0; }
      if (r.renamed > (profile.renamed || 0)) { profile.renamed = r.renamed; profile.name = r.name; $("nameInput").value = r.name; }
      persist();
      effects.clear();
      for (const e of r.effects) {
        if (e.kind !== "endrun") effects.set(e.kind, performance.now() + e.left * 1000);
        else if (!seenEnds.has(e.id)) {
          seenEnds.add(e.id);
          if (state === "play") { tainted = true; die(); }
        }
      }
    },
    record(on) { recording = on; recorded = []; },
    takeFrames: () => recorded.splice(0),
    // show a frame of someone else's run; null goes back to where the player was
    watch(frame, host) {
      if (!frame) {
        watched = null;
        if (state === "watch") setState(beforeWatch);
        return;
      }
      if (state !== "watch") {
        beforeWatch = state === "play" || state === "pause" ? "pause" : state === "dying" ? "menu" : state;
        watchedTrail = [];
        setState("watch");
      }
      watchedTrail.push({ x: frame.x, y: frame.y });
      if (watchedTrail.length > 8) watchedTrail.shift();
      watched = { frame, host };
    },
  };
  requestAnimationFrame(frame);
})();
