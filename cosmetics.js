// Every cube color, hat and trail, how each is unlocked, and how to draw it.
// The game, locker room and leaderboard all draw through drawAvatar, so they always match.
(() => {
  const TAU = Math.PI * 2;

  // unlock: [stat, target]. "rank" means "reach this place or better".
  const item = (id, name, unlock, extra) => ({ id, name, unlock, ...extra });

  const colors = [
    item("blue", "Classic Blue", null, { fill: "#2f7bff" }),
    item("cyan", "Ice", ["runs", 1], { fill: "#35d6f5" }),
    item("green", "Lime", ["best", 5], { fill: "#46d96b" }),
    item("orange", "Tangerine", ["best", 10], { fill: "#ff9633" }),
    item("purple", "Grape", ["best", 15], { fill: "#9a5cff" }),
    item("pink", "Bubblegum", ["runs", 10], { fill: "#ff6fb5" }),
    item("yellow", "Lemon", ["jumps", 100], { fill: "#ffd83d" }),
    item("white", "Ghost", ["best", 25], { fill: "#e8eefc" }),
    item("red", "Danger", ["close", 15], { fill: "#ff4459" }),
    item("shadow", "Shadow", ["total", 300], { fill: "#2a2f45" }),
    item("rainbow", "Rainbow", ["best", 35], { fill: "rainbow" }),
    item("gold", "Solid Gold", ["rank", 1], { fill: "#f5b921" }),
    item("galaxy", "Galaxy", ["gift", "galaxy"], { fill: "galaxy" }),
  ];

  const hats = [
    item("none", "No Hat", null),
    item("cap", "Ball Cap", ["runs", 1]),
    item("beanie", "Beanie", ["best", 5]),
    item("headband", "Headband", ["best", 10]),
    item("party", "Party Hat", ["best", 15]),
    item("phones", "Headphones", ["best", 20]),
    item("glasses", "Smart Specs", ["runs", 10]),
    item("bow", "Bow", ["runs", 25]),
    item("propeller", "Propeller", ["jumps", 250]),
    item("tophat", "Top Hat", ["best", 25]),
    item("horns", "Little Horns", ["close", 30]),
    item("wizard", "Wizard Hat", ["best", 30]),
    item("viking", "Viking Helm", ["best", 35]),
    item("halo", "Halo", ["best", 40]),
    item("antenna", "Antenna", ["total", 600]),
    item("chef", "Chef Hat", ["runs", 50]),
    item("star", "Top 20 Star", ["rank", 20]),
    item("bronze", "Bronze Crown", ["rank", 3]),
    item("silver", "Silver Crown", ["rank", 2]),
    item("crown", "Champion Crown", ["rank", 1]),
    item("wings", "Golden Wings", ["gift", "wings"]),
    item("jester", "Jester Hat", ["gift", "jester"]),
    item("vip", "VIP Shades", ["gift", "vip"]),
    item("tiara", "Diamond Tiara", ["gift", "tiara"]),
  ];

  const trails = [
    item("none", "No Trail", null),
    item("fade", "Afterimage", ["runs", 1]),
    item("dots", "Bubbles", ["best", 5]),
    item("spark", "Sparks", ["best", 15]),
    item("fire", "Fire", ["best", 20]),
    item("snow", "Snow", ["runs", 25]),
    item("pixel", "Pixels", ["jumps", 500]),
    item("hearts", "Hearts", ["total", 300]),
    item("rainbow", "Rainbow", ["best", 30]),
    item("lightning", "Lightning", ["best", 45]),
    item("stars", "Stardust", ["rank", 20]),
    item("royal", "Royal Gold", ["rank", 1]),
    item("confetti", "Confetti", ["gift", "confetti"]),
  ];

  const sets = { color: colors, hat: hats, trail: trails };
  const find = (kind, id) => sets[kind].find((i) => i.id === id) || sets[kind][0];

  function describe(unlock) {
    if (!unlock) return "Free";
    const [stat, n] = unlock;
    switch (stat) {
      case "gift": return "Admin gift only";
      case "runs": return n === 1 ? "Play your first run" : `Play ${n} runs`;
      case "best": return `Survive ${n} seconds`;
      case "jumps": return `Jump ${n} times`;
      case "close": return `Get ${n} near misses`;
      case "total": return `Survive ${n / 60} minutes in total`;
      case "rank": return n === 20 ? "Reach the global top 20" : `Reach ${["1st", "2nd", "3rd"][n - 1]} place globally`;
    }
  }

  function isUnlocked(it, stats) {
    if (!it.unlock) return true;
    const [stat, n] = it.unlock;
    if (stat === "gift") return Boolean(stats.gifts?.includes(n));
    if (stat === "rank") return stats.bestRank != null && stats.bestRank <= n;
    return stats[stat] >= n;
  }

  // ---------- drawing helpers ----------
  function shape(ctx, fill, points, stroke) {
    ctx.beginPath();
    points.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
    ctx.closePath();
    ctx.fillStyle = fill;
    ctx.fill();
    if (stroke) { ctx.strokeStyle = stroke; ctx.stroke(); }
  }
  function circle(ctx, x, y, r, fill) {
    ctx.beginPath(); ctx.arc(x, y, r, 0, TAU); ctx.fillStyle = fill; ctx.fill();
  }
  function box(ctx, x, y, w, h, r, fill) {
    ctx.beginPath(); ctx.roundRect(x, y, w, h, r); ctx.fillStyle = fill; ctx.fill();
  }
  function arc(ctx, x, y, rx, ry, a0, a1, color, width) {
    ctx.beginPath(); ctx.ellipse(x, y, rx, ry, 0, a0, a1);
    ctx.strokeStyle = color; ctx.lineWidth = width; ctx.stroke();
  }
  function star(ctx, x, y, r, fill) {
    const pts = [];
    for (let i = 0; i < 10; i++) {
      const a = -Math.PI / 2 + (i * Math.PI) / 5, d = i % 2 ? r * 0.45 : r;
      pts.push([x + Math.cos(a) * d, y + Math.sin(a) * d]);
    }
    shape(ctx, fill, pts);
  }
  function crown(ctx, fill, edge, gem) {
    shape(ctx, fill, [[-.38, -.48], [-.44, -.86], [-.2, -.66], [0, -.96], [.2, -.66], [.44, -.86], [.38, -.48]], edge);
    box(ctx, -.39, -.54, .78, .1, .03, edge);
    circle(ctx, 0, -.65, .065, gem);
    [[-.44, -.86], [0, -.96], [.44, -.86]].forEach(([x, y]) => circle(ctx, x, y, .055, fill));
  }

  // Coordinates are in cube-widths: the cube spans -0.5..0.5 on both axes.
  const hatArt = {
    none() {},
    cap(c) {
      c.beginPath(); c.ellipse(0, -.47, .38, .3, 0, Math.PI, TAU); c.fillStyle = "#e5383b"; c.fill();
      box(c, .1, -.54, .56, .1, .05, "#b21e2b");
      circle(c, 0, -.77, .05, "#fff");
    },
    beanie(c) {
      c.beginPath(); c.ellipse(0, -.46, .46, .4, 0, Math.PI, TAU); c.fillStyle = "#2fb8a6"; c.fill();
      box(c, -.5, -.55, 1, .16, .06, "#1e8577");
      circle(c, 0, -.88, .11, "#eafffb");
    },
    headband(c, t) {
      box(c, -.52, -.42, 1.04, .13, .03, "#ff4459");
      const w = Math.sin(t * 8) * .05;
      shape(c, "#ff4459", [[-.5, -.4], [-.82, -.5 + w], [-.76, -.37 + w]]);
      shape(c, "#d92c43", [[-.5, -.34], [-.8, -.24 - w], [-.7, -.14 - w]]);
    },
    party(c) {
      shape(c, "#9a5cff", [[-.3, -.48], [0, -1.08], [.3, -.48]]);
      shape(c, "#ffd83d", [[-.2, -.68], [-.14, -.8], [.14, -.8], [.2, -.68]]);
      circle(c, 0, -1.08, .09, "#ff6fb5");
    },
    phones(c) {
      arc(c, 0, -.12, .57, .54, Math.PI, TAU, "#c9d4f2", .09);
      box(c, -.68, -.25, .22, .42, .09, "#ff6fb5");
      box(c, .46, -.25, .22, .42, .09, "#ff6fb5");
    },
    glasses(c) {
      [-.2, .2].forEach((x) => {
        box(c, x - .17, -.25, .34, .32, .09, "rgba(170,220,255,.18)");
        c.strokeStyle = "#0b0f1e"; c.lineWidth = .055; c.stroke();
      });
      box(c, -.04, -.14, .08, .05, .02, "#0b0f1e");
    },
    bow(c) {
      shape(c, "#ff4f9a", [[0, -.56], [-.36, -.76], [-.36, -.38]]);
      shape(c, "#ff4f9a", [[0, -.56], [.36, -.76], [.36, -.38]]);
      circle(c, 0, -.56, .1, "#ffa6cd");
    },
    propeller(c, t) {
      c.beginPath(); c.ellipse(0, -.47, .36, .24, 0, Math.PI, TAU); c.fillStyle = "#ffd83d"; c.fill();
      box(c, -.03, -.86, .06, .18, .02, "#c9d4f2");
      const w = .08 + Math.abs(Math.cos(t * 14)) * .3;
      c.beginPath(); c.ellipse(-w, -.86, w, .07, 0, 0, TAU); c.fillStyle = "#ff4459"; c.fill();
      c.beginPath(); c.ellipse(w, -.86, w, .07, 0, 0, TAU); c.fillStyle = "#46d96b"; c.fill();
    },
    tophat(c) {
      box(c, -.3, -1.05, .6, .56, .05, "#141827");
      box(c, -.3, -.66, .6, .11, 0, "#c22b45");
      box(c, -.48, -.55, .96, .1, .05, "#141827");
      box(c, -.23, -.99, .06, .3, .03, "#3b4468");
    },
    horns(c) {
      shape(c, "#ff4459", [[-.44, -.48], [-.46, -.82], [-.18, -.48]]);
      shape(c, "#ff4459", [[.44, -.48], [.46, -.82], [.18, -.48]]);
    },
    wizard(c) {
      shape(c, "#3a3fbf", [[-.4, -.5], [.04, -1.16], [.22, -1.06], [.12, -.98], [.4, -.5]]);
      box(c, -.56, -.56, 1.12, .11, .055, "#2b2f96");
      star(c, -.08, -.7, .11, "#ffd83d");
      star(c, .12, -.86, .06, "#ffd83d");
    },
    viking(c) {
      shape(c, "#f3ead2", [[-.4, -.6], [-.74, -.7], [-.72, -1.02], [-.56, -.8], [-.36, -.76]]);
      shape(c, "#f3ead2", [[.4, -.6], [.74, -.7], [.72, -1.02], [.56, -.8], [.36, -.76]]);
      c.beginPath(); c.ellipse(0, -.46, .48, .38, 0, Math.PI, TAU); c.fillStyle = "#8d99b3"; c.fill();
      box(c, -.5, -.53, 1, .12, .03, "#5d6884");
      [-.3, 0, .3].forEach((x) => circle(c, x, -.47, .035, "#e4e9f5"));
    },
    halo(c, t) {
      const y = -.82 + Math.sin(t * 3) * .04;
      arc(c, 0, y, .38, .11, 0, TAU, "rgba(255,221,90,.35)", .17);
      arc(c, 0, y, .38, .11, 0, TAU, "#ffe27a", .07);
    },
    antenna(c, t) {
      const x = Math.sin(t * 5) * .08;
      c.beginPath(); c.moveTo(0, -.5); c.quadraticCurveTo(0, -.72, x, -.9);
      c.strokeStyle = "#c9d4f2"; c.lineWidth = .06; c.stroke();
      circle(c, x, -.93, .11, "#5dffb0");
    },
    chef(c) {
      [[-.22, -.82, .19], [.22, -.82, .19], [0, -.9, .23]].forEach(([x, y, r]) => circle(c, x, y, r, "#f4f7ff"));
      box(c, -.32, -.82, .64, .36, .04, "#f4f7ff");
      box(c, -.32, -.57, .64, .05, 0, "#c3cce3");
    },
    star(c, t) {
      const y = -.82 + Math.sin(t * 3) * .05;
      circle(c, 0, y, .24, "rgba(255,216,61,.2)");
      star(c, 0, y, .22, "#ffd83d");
    },
    wings(c, t) {
      const flap = Math.sin(t * 6) * .08;
      for (const s of [-1, 1]) {
        shape(c, "#ffd43b", [[s * .48, -.1], [s * .98, -.5 - flap], [s * .86, -.16], [s, -.1 - flap], [s * .78, .06], [s * .86, .2], [s * .48, .16]], "#c78a05");
      }
    },
    jester(c) {
      shape(c, "#9a5cff", [[-.42, -.48], [-.74, -.86], [-.14, -.74], [0, -.48]]);
      shape(c, "#46d96b", [[0, -.48], [.14, -.74], [.74, -.86], [.42, -.48]]);
      shape(c, "#ff4459", [[-.2, -.48], [0, -1.04], [.2, -.48]]);
      [[-.74, -.86], [0, -1.04], [.74, -.86]].forEach(([x, y]) => circle(c, x, y, .08, "#ffd83d"));
      box(c, -.46, -.55, .92, .1, .04, "#ffd83d");
    },
    vip(c) {
      box(c, -.44, -.23, .88, .08, .03, "#ffd43b");
      [-.21, .21].forEach((x) => { box(c, x - .17, -.23, .34, .27, .1, "#14151f"); box(c, x - .1, -.18, .1, .05, .02, "#fff"); });
    },
    tiara(c, t) {
      arc(c, 0, -.34, .4, .22, Math.PI * 1.1, Math.PI * 1.9, "#e4efff", .07);
      [[-.24, -.6, .07], [0, -.68, .11], [.24, -.6, .07]].forEach(([x, y, r]) => shape(c, "#7fe3ff", [[x, y - r], [x + r, y], [x, y + r], [x - r, y]], "#fff"));
      star(c, .12, -.8, .05 + Math.abs(Math.sin(t * 4)) * .04, "#fff");
    },
    bronze(c) { crown(c, "#d08447", "#8f5126", "#7fe3ff"); },
    silver(c) { crown(c, "#dbe4f4", "#8c99b5", "#4d8dff"); },
    crown(c) { crown(c, "#ffd43b", "#c78a05", "#ff3355"); },
  };

  function fillFor(id, t) {
    const f = find("color", id).fill;
    if (f === "galaxy") return `hsl(${255 + Math.sin(t * 1.7) * 45} 80% 48%)`;
    return f === "rainbow" ? `hsl(${(t * 80) % 360} 90% 60%)` : f;
  }

  // x, y is the cube centre. opts: look {x,y} in -1..1, blink, dead, scared, t (seconds).
  function drawAvatar(ctx, x, y, size, loadout, opts = {}) {
    const t = opts.t || 0;
    const look = opts.look || { x: 0, y: 0 };
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(size * (opts.sx || 1), size * (opts.sy || 1));
    ctx.lineJoin = ctx.lineCap = "round";
    ctx.lineWidth = .04;

    box(ctx, -.5, -.5, 1, 1, .16, fillFor(loadout.color, t));
    box(ctx, -.5, .22, 1, .28, [0, 0, .16, .16], "rgba(0,0,20,.18)");
    box(ctx, -.4, -.43, .8, .09, .045, "rgba(255,255,255,.28)");
    ctx.beginPath(); ctx.roundRect(-.5, -.5, 1, 1, .16);
    ctx.strokeStyle = "rgba(255,255,255,.8)"; ctx.stroke();

    for (const ex of [-.2, .2]) {
      const ey = -.09;
      if (opts.dead) {
        ctx.beginPath();
        ctx.moveTo(ex - .09, ey - .09); ctx.lineTo(ex + .09, ey + .09);
        ctx.moveTo(ex + .09, ey - .09); ctx.lineTo(ex - .09, ey + .09);
        ctx.strokeStyle = "#0b0f1e"; ctx.lineWidth = .065; ctx.stroke();
      } else if (opts.blink) {
        box(ctx, ex - .12, ey - .025, .24, .05, .025, "#0b0f1e");
      } else {
        const r = opts.scared ? .165 : .145;
        circle(ctx, ex, ey, r, "#fff");
        circle(ctx, ex + look.x * .06, ey + look.y * .06, opts.scared ? .055 : .078, "#0b0f1e");
        circle(ctx, ex + look.x * .06 - .025, ey + look.y * .06 - .03, .025, "#fff");
      }
    }

    ctx.lineWidth = .04;
    (hatArt[find("hat", loadout.hat).id])(ctx, t);
    ctx.restore();
  }

  // points are oldest → newest cube centres.
  function drawTrail(ctx, points, size, loadout, t) {
    const id = find("trail", loadout.trail).id;
    const n = points.length;
    if (id === "none" || n < 2) return;
    ctx.save();
    ctx.lineCap = ctx.lineJoin = "round";

    if (id === "rainbow" || id === "lightning" || id === "royal") {
      for (let i = 1; i < n; i++) {
        const a = points[i - 1], b = points[i], k = i / n;
        const j = id === "lightning" ? Math.sin(i * 12.9 + t * 30) * size * .3 : 0;
        const j0 = id === "lightning" ? Math.sin((i - 1) * 12.9 + t * 30) * size * .3 : 0;
        ctx.globalAlpha = k * .85;
        ctx.strokeStyle = id === "rainbow" ? `hsl(${(i * 16 + t * 120) % 360} 95% 62%)` : id === "royal" ? "#ffd43b" : "#9fe8ff";
        ctx.lineWidth = id === "lightning" ? 1 + k * 3 : size * k * .7;
        ctx.beginPath(); ctx.moveTo(a.x, a.y + j0); ctx.lineTo(b.x, b.y + j); ctx.stroke();
        if (id === "royal" && i % 3 === 0) star(ctx, b.x, b.y + Math.sin(i * 7 + t * 9) * size * .4, 2 + k * 4, "#fff3bd");
      }
    } else {
      for (let i = 0; i < n - 1; i += id === "fade" ? 3 : 2) {
        const p = points[i], k = (i + 1) / n;
        const wob = Math.sin(i * 7.3 + t * 6) * size * .28;
        ctx.globalAlpha = k * .8;
        if (id === "fade") {
          const s = size * (.5 + k * .45);
          box(ctx, p.x - s / 2, p.y - s / 2, s, s, s * .16, fillFor(loadout.color, t));
          ctx.globalAlpha = 0;
        } else if (id === "dots") {
          circle(ctx, p.x + wob * .4, p.y + wob, size * .16 * k + 1, "#8fd3ff");
        } else if (id === "spark") {
          box(ctx, p.x + wob, p.y - wob * .6, 3 + k * 4, 3 + k * 4, 1, i % 4 ? "#ffe066" : "#fff");
        } else if (id === "fire") {
          circle(ctx, p.x + wob * .3, p.y - (1 - k) * size * .7, size * .34 * k, k > .7 ? "#ffd83d" : k > .4 ? "#ff8a2a" : "#e5383b");
        } else if (id === "snow") {
          circle(ctx, p.x + wob, p.y + (1 - k) * size * .6, 1.5 + k * 3, "#f4f9ff");
        } else if (id === "pixel") {
          const s = size * .28;
          box(ctx, Math.round((p.x + wob) / s) * s, Math.round(p.y / s) * s, s, s, 0, `hsl(${200 + (i % 5) * 18} 95% 62%)`);
        } else if (id === "hearts") {
          const s = size * (.12 + k * .14), hx = p.x + wob * .5, hy = p.y + wob * .5;
          ctx.fillStyle = "#ff5c93";
          ctx.beginPath();
          ctx.moveTo(hx, hy + s);
          ctx.bezierCurveTo(hx - s * 1.8, hy - s * .2, hx - s * .6, hy - s * 1.4, hx, hy - s * .4);
          ctx.bezierCurveTo(hx + s * .6, hy - s * 1.4, hx + s * 1.8, hy - s * .2, hx, hy + s);
          ctx.fill();
        } else if (id === "confetti") {
          box(ctx, p.x + wob, p.y - wob * .7, 3 + k * 4, 2 + k * 2, 1, `hsl(${(i * 67) % 360} 95% 62%)`);
        } else if (id === "stars") {
          star(ctx, p.x + wob, p.y - wob * .5, 3 + k * 6, i % 4 ? "#fff" : "#ffd83d");
        }
      }
    }
    ctx.restore();
  }

  window.Cosmetics = { sets, find, describe, isUnlocked, drawAvatar, drawTrail };
})();
