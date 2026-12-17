/* The way in: TheCreatorHub in the middle of a curved wall of what it makes: every style, and finished work.
   The wall stands still. Move to turn it and look around, rest on a tile and it plays,
   scroll (or press Enter) and the wall flies past and the app is there.
   It stands on its own: it only adds one layer on top of the page and removes it again. */
(function () {
  "use strict";
  var h = location.hash || "";
  if (/access_token=|error=|error_description=/.test(h) || /[?&]nointro\b/.test(location.search)) return;
  // Once per visit: the wall greets you when you arrive. A refresh, or coming back to the tab, stays on the page you were on.
  try { var seenKey = "chi-seen:" + location.pathname; if (sessionStorage.getItem(seenKey)) return; sessionStorage.setItem(seenKey, "1"); } catch (e) {}
  var me = document.currentScript, BASE = (me && me.getAttribute("data-base")) || "../media/wall/", LABEL = (me && me.getAttribute("data-label")) || "Log in";
  var calm = false; try { calm = matchMedia("(prefers-reduced-motion: reduce)").matches; } catch (e) {}

  /* What is on the wall: finished work, each an 8-second silent clip with a clean first frame (media/wall).
     Seven columns, upright and wide in turn; the middle one is wide and holds the two James Staines clips either side of the name.
     To add a clip, drop NAME.mp4 and NAME.jpg in media/wall and put NAME in a column of the same shape. */
  var COLS = [["w", ["w20", "w21", "w05", "w07", "w14", "w06"]], ["t", ["w03", "w17", "w13", "w16", "w18"]], ["w", ["w07", "w15", "w06", "w21", "w19", "w05"]], ["t", ["w02", "w04", "w11", "w16", "w01"]],
    ["w", ["w15", "w19", "w08", "w22", "w14", "w06"]],
    ["t", ["w17", "w18", "w13", "w03", "w01"]], ["w", ["w21", "w05", "w20", "w15", "w07", "w19"]], ["t", ["w04", "w03", "w02", "w13", "w16"]], ["w", ["w06", "w07", "w15", "w20", "w14", "w05"]]];

  var css = "" +
    "#chi{position:fixed;inset:0;z-index:99999;background:#050506;overflow:hidden;color:#fff;font-family:inherit;transition:opacity .55s ease;touch-action:none;cursor:default}" +
    "#chi.out{opacity:0;pointer-events:none}" +
    "#chi .chi-stage{position:absolute;left:50%;top:50%;width:0;height:0;transform-style:preserve-3d;will-change:transform}" +
    "#chi .chi-col{position:absolute;left:0;top:0;transform-style:preserve-3d;display:flex;flex-direction:column;justify-content:center;gap:var(--gap)}" +
    "#chi .chi-col.w .chi-t{width:var(--ww)}#chi .chi-t{position:relative;width:var(--w);border-radius:12px;overflow:hidden;background:#111113;box-shadow:0 0 0 1px rgba(255,255,255,.08),0 24px 60px rgba(0,0,0,.55);transition:transform .35s cubic-bezier(.23,1,.32,1),box-shadow .3s,filter .3s;filter:brightness(.78);flex:none}" +
    "#chi .chi-t.w{aspect-ratio:16/9}#chi .chi-t.t{aspect-ratio:9/16}" +
    "#chi .chi-t:hover{filter:none;transform:scale(1.04);box-shadow:0 0 0 1px rgba(255,255,255,.3),0 30px 80px rgba(0,0,0,.7)}" +
    "#chi .chi-t img,#chi .chi-t video{position:absolute;inset:0;display:block;width:100%;height:100%;object-fit:cover}" +
    "#chi .chi-t video{opacity:0;transition:opacity .25s}#chi .chi-t.playing video{opacity:1}" +
    "#chi .chi-t .sv{position:absolute;inset:0;width:100%!important;height:100%!important;aspect-ratio:auto!important;border-radius:0!important}" +
    "#chi .chi-cap{position:absolute;left:0;right:0;bottom:0;padding:38px 16px 14px;display:flex;align-items:baseline;gap:8px;background:linear-gradient(transparent,rgba(0,0,0,.72));font-size:15px;font-weight:600;letter-spacing:-.01em;pointer-events:none}" +
    "#chi .chi-cap small{font-size:11px;font-weight:500;letter-spacing:.06em;text-transform:uppercase;color:rgba(255,255,255,.6)}" +
    "#chi .chi-veil{position:absolute;inset:0;background:radial-gradient(46vmin 30vmin at 50% 50%,rgba(5,5,6,.9),rgba(5,5,6,.6) 55%,rgba(5,5,6,0) 100%);pointer-events:none;transition:opacity .3s}" +
    "#chi .chi-mid{position:absolute;inset:0;display:grid;place-content:center;justify-items:center;gap:18px;text-align:center;padding:24px;will-change:transform,opacity;pointer-events:none}" +
    "#chi .chi-name{margin:0;font-size:clamp(34px,10.5vw,104px);line-height:.95;letter-spacing:-.045em;font-weight:500;color:#fff;text-shadow:0 4px 40px rgba(0,0,0,.8)}" +
    "#chi .chi-name b{font-weight:700;color:#fff}" +
    "#chi .chi-sub{margin:0;font-size:clamp(14px,1.5vw,17px);color:rgba(255,255,255,.7);text-shadow:0 2px 20px rgba(0,0,0,.9)}" +
    "#chi .chi-go{all:unset;box-sizing:border-box;pointer-events:auto;cursor:pointer;margin-top:8px;padding:14px 30px;border-radius:999px;background:#fff;color:#09090a;font-size:15.5px;font-weight:600;letter-spacing:-.01em;box-shadow:0 10px 40px rgba(255,255,255,.14);transition:transform .2s cubic-bezier(.23,1,.32,1),box-shadow .2s}" +
    "#chi .chi-go:hover{transform:translateY(-1px) scale(1.03);box-shadow:0 14px 50px rgba(255,255,255,.22)}" +
    "#chi .chi-go:focus-visible{outline:2px solid #fff;outline-offset:3px}" +
    "#chi .chi-hint{position:absolute;left:0;right:0;bottom:calc(22px + env(safe-area-inset-bottom,0px));text-align:center;font-size:12.5px;color:rgba(255,255,255,.72);text-shadow:0 1px 12px rgba(0,0,0,.95),0 0 3px rgba(0,0,0,.8);pointer-events:none}";

  function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; }

  var WATCH = [];
  function tile(it) {
    var t = el("div", "chi-t " + it.shape), vid = null;
    var im = el("img"); im.src = it.img; im.alt = ""; im.decoding = "async"; im.draggable = false; t.appendChild(im);
    var src = it.vid;
    if (src && !calm) {
      // Every clip plays by itself, silently, while it is on screen, and rests when it is turned out of view.
      const start = function () { if (!vid) { vid = el("video"); vid.muted = true; vid.defaultMuted = true; vid.loop = true; vid.playsInline = true; vid.setAttribute("playsinline", ""); vid.setAttribute("muted", ""); vid.preload = "auto"; vid.src = src; vid.addEventListener("playing", function () { t.classList.add("playing"); }); t.appendChild(vid); }
        var p = vid.play(); if (p && p.catch) p.catch(function () {}); };
      const stop = function () { if (vid) vid.pause(); };
      if ("IntersectionObserver" in window) { WATCH.push([t, start, stop]); } else { t.addEventListener("pointerenter", start); t.addEventListener("pointerleave", stop); }
    }
    return t;
  }

  function build() {
    if (document.getElementById("chi")) return;
    var st = el("style"); st.id = "chi-css"; st.textContent = css; document.head.appendChild(st);
    var root = el("div"); root.id = "chi"; root.setAttribute("role", "dialog"); root.setAttribute("aria-label", "TheCreatorHub");
    // A column is always taller than any screen: its clips repeat above and below, so no edge can be reached.
    function fill(list, unit) { var out = list.slice(), a = list.length - 1, b = 0; while (out.length * unit < 7.2) { out.unshift(list[a]); out.push(list[b]); a = (a - 1 + list.length) % list.length; b = (b + 1) % list.length; } return out; }
    var stage = el("div", "chi-stage"); var cols = [], N = COLS.length, c;
    for (c = 0; c < N; c++) { var col = el("div", "chi-col " + COLS[c][0]); fill(COLS[c][1], COLS[c][0] === "w" ? 1.012 : 1.806).forEach(function (n) { col.appendChild(tile({img:BASE + n + ".jpg", vid:BASE + n + ".mp4", shape:COLS[c][0]})); }); stage.appendChild(col); cols.push(col); }
    var mid = el("div", "chi-mid"); var name = el("h1", "chi-name"); name.appendChild(document.createTextNode("The")); name.appendChild(el("b", "", "Creator")); name.appendChild(document.createTextNode("Hub"));
    var go = el("button", "chi-go", LABEL); go.type = "button"; go.id = "chi-go";
    mid.appendChild(name); mid.appendChild(go);
    var veil = el("div", "chi-veil");
    root.appendChild(stage); root.appendChild(veil); root.appendChild(mid);
    root.appendChild(el("div", "chi-hint", calm ? "Press Enter to go in" : "Move to look around"));
    document.body.appendChild(root);
    if (WATCH.length) { var io = new IntersectionObserver(function (es) { es.forEach(function (e) { var w = WATCH.filter(function (x) { return x[0] === e.target; })[0]; if (!w) return; if (e.isIntersecting) w[1](); else w[2](); }); }, { root: null, rootMargin: "60px" }); WATCH.forEach(function (w) { io.observe(w[0]); }); }

    var W = 300, R = 1100, TURN = 20, ANG = [], mx = 0, my = 0, sx = 0, sy = 0, cx = 0, cy = 0, last = 0, p = 0, target = 0, done = false, raf = 0, bail = 0;
    function size() {
      var vw = innerWidth; W = Math.max(250, Math.min(560, vw * 0.36)); R = Math.max(900, vw * 1.5); var P = R * 1.75, gap = W * 0.028, mid = (N - 1) / 2, c;
      root.style.perspective = P.toFixed(0) + "px"; root.style.setProperty("--w", W.toFixed(0) + "px"); root.style.setProperty("--ww", (W * 1.75).toFixed(0) + "px"); root.style.setProperty("--gap", gap.toFixed(0) + "px");
      var wide = function (i) { return COLS[i][0] === "w" ? W * 1.75 : W; };
      ANG[mid] = 0;
      for (c = mid + 1; c < N; c++) ANG[c] = ANG[c - 1] + ((wide(c - 1) + wide(c)) / 2 + gap) / R * 180 / Math.PI;
      for (c = mid - 1; c >= 0; c--) ANG[c] = ANG[c + 1] - ((wide(c + 1) + wide(c)) / 2 + gap) / R * 180 / Math.PI;
      for (c = 0; c < N; c++) { cols[c].style.left = (-wide(c) / 2).toFixed(0) + "px"; cols[c].style.height = "0px"; }
      // how far the wall may turn before its last column would leave a gap at the side of the screen
      var edge = ANG[N - 1] + (wide(N - 1) / 2) / R * 180 / Math.PI, view = Math.atan((vw / 2) / (P * 0.62)) * 180 / Math.PI;
      TURN = Math.max(3, Math.min(34, edge - view - 8));
      place();
    }
    function place() {
      var e = p * p * (3 - 2 * p);   // eased
      stage.style.transform = "translateZ(" + (e * R * 1.7).toFixed(1) + "px) translateY(" + (cy * -14).toFixed(1) + "px) rotateX(" + (cy * 1.6).toFixed(2) + "deg) rotateY(" + (cx * TURN).toFixed(2) + "deg)";
      for (var c = 0; c < N; c++) { var off = c - (N - 1) / 2; cols[c].style.transform = "rotateY(" + (ANG[c] * (1 + e * 0.9)).toFixed(2) + "deg) translateZ(" + (-R + (off === 0 ? e * -R : 0)).toFixed(1) + "px)"; cols[c].style.opacity = off === 0 ? String(Math.max(0, 1 - e * 2.2)) : "1"; }
      mid.style.opacity = String(Math.max(0, 1 - e * 1.8)); mid.style.transform = "scale(" + (1 + e * 0.5).toFixed(3) + ")"; veil.style.opacity = mid.style.opacity;
    }
    function tick() {
      raf = 0; if (done) return;
      // two soft steps, timed by the clock: the wall glides after the hand and never jitters, at any frame rate
      var now = performance.now(), dt = Math.min(50, now - (last || now - 16.7)) / 16.7, k = 1 - Math.pow(1 - 0.085, dt); last = now;
      sx += (mx - sx) * k; sy += (my - sy) * k; cx += (sx - cx) * k; cy += (sy - cy) * k; p += (target - p) * (1 - Math.pow(1 - 0.09, dt));
      if (target >= 1 && p > 0.985) { close(); return; }
      place();
      if (Math.abs(mx - cx) > 0.0005 || Math.abs(my - cy) > 0.0005 || Math.abs(target - p) > 0.001) raf = requestAnimationFrame(tick); else last = 0;
    }
    function kick() { if (!raf && !done) raf = requestAnimationFrame(tick); if (target >= 1 && !bail) bail = setTimeout(close, 1800); }   // never leave anyone stuck behind the wall
    function close() {
      if (done) return; done = true; root.classList.add("out"); try { window.dispatchEvent(new Event("chi:done")); } catch (e) {}
      window.removeEventListener("keydown", onKey, true); window.removeEventListener("resize", size); window.removeEventListener("deviceorientation", onTilt);
      setTimeout(function () { if (root.parentNode) root.parentNode.removeChild(root); if (st.parentNode) st.parentNode.removeChild(st); }, 600);
    }
    function enter() { if (calm) { close(); return; } target = 1; kick(); }
    function onKey(e) { if (e.key === "Enter" || e.key === " " || e.key === "ArrowDown" || e.key === "Escape") { e.preventDefault(); e.stopPropagation(); enter(); } }
    var onTilt = function () {};
    go.addEventListener("click", enter);
    window.addEventListener("keydown", onKey, true); window.addEventListener("resize", size);
    if (!calm) {
      var pan = 0, ptr = 0;
      root.addEventListener("pointermove", function (e) { if (e.pointerType === "touch") return; ptr = (e.clientX / innerWidth) * 2 - 1; mx = Math.max(-1, Math.min(1, ptr + pan)); my = (e.clientY / innerHeight) * 2 - 1; kick(); });
      root.addEventListener("wheel", function (e) { e.preventDefault(); if (target >= 1) return;
        if (Math.abs(e.deltaX) > Math.abs(e.deltaY)) { pan = Math.max(-0.9, Math.min(0.9, pan + e.deltaX / 700)); mx = Math.max(-1, Math.min(1, ptr + pan)); }
        else { target = Math.max(0, Math.min(1, target + e.deltaY / 900)); if (target > 0.6) target = 1; }
        kick(); }, { passive: false });
      var tx0 = null, ty0 = null, t0 = 0, m0 = 0;
      root.addEventListener("touchstart", function (e) { tx0 = e.touches[0].clientX; ty0 = e.touches[0].clientY; t0 = target; m0 = pan; }, { passive: true });
      root.addEventListener("touchmove", function (e) { if (ty0 === null || target >= 1) return; var dx = e.touches[0].clientX - tx0, dy = ty0 - e.touches[0].clientY;
        if (Math.abs(dx) > Math.abs(dy)) { pan = Math.max(-0.9, Math.min(0.9, m0 - dx / (innerWidth * 0.6))); mx = Math.max(-1, Math.min(1, ptr + pan)); } else { target = Math.max(0, Math.min(1, t0 + dy / 420)); if (target > 0.55) target = 1; } kick(); }, { passive: true });
      root.addEventListener("touchend", function () { ty0 = null; if (target < 1) { target = 0; kick(); } });
      /* On a phone or tablet the wall follows the device: lean it left or right and the wall turns, lean it up or down and it tips.
         Where it is held when it starts is the middle. iPhones ask once before a page may read the tilt, and only after a tap. */
      var hint = root.querySelector(".chi-hint"), base = null, tilting = false;
      onTilt = function (e) {
        if (e.gamma == null || e.beta == null || done) return;
        var a = 0; try { a = (screen.orientation && screen.orientation.angle) || window.orientation || 0; } catch (x) {}
        var lr = a === 90 ? e.beta : a === -90 || a === 270 ? -e.beta : e.gamma, ud = a === 90 ? -e.gamma : a === -90 || a === 270 ? e.gamma : e.beta;
        if (!base) base = [lr, ud];
        base[0] += (lr - base[0]) * 0.004; base[1] += (ud - base[1]) * 0.004;   // drifts to how it is held now, so it never sticks at one side
        ptr = Math.max(-1, Math.min(1, (lr - base[0]) / 22)); mx = Math.max(-1, Math.min(1, ptr + pan)); my = Math.max(-1, Math.min(1, (ud - base[1]) / 22));
        if (!tilting) { tilting = true; if (hint) hint.textContent = "Tilt your phone to look around"; }
        kick();
      };
      var touchy = false; try { touchy = matchMedia("(pointer: coarse)").matches; } catch (e) {}
      if (touchy && "DeviceOrientationEvent" in window) {
        var DO = window.DeviceOrientationEvent;
        if (typeof DO.requestPermission === "function") {
          if (hint) hint.textContent = "Tap, then tilt your phone to look around";
          var ask = function (e) { if (e.target === go) return; root.removeEventListener("click", ask, true); try { DO.requestPermission().then(function (r) { if (r === "granted") window.addEventListener("deviceorientation", onTilt); else if (hint) hint.textContent = "Swipe to look around"; }).catch(function () { if (hint) hint.textContent = "Swipe to look around"; }); } catch (x) {} };
          root.addEventListener("click", ask, true);
        } else { if (hint) hint.textContent = "Swipe to look around"; window.addEventListener("deviceorientation", onTilt); }
      }
    }
    size(); try { go.focus({ preventScroll: true }); } catch (e) {}
  }
  if (document.body) build(); else document.addEventListener("DOMContentLoaded", build);
})();
