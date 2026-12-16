/* The way in: TheCreatorHub in the middle of a curved wall of creators' work.
   Move to look around, scroll (or press Enter) and the wall flies past and the app is there.
   It stands on its own: it only adds one layer on top of the page and removes it again. */
(function () {
  "use strict";
  var h = location.hash || "";
  if (/access_token=|error=|error_description=/.test(h) || /[?&]nointro\b/.test(location.search)) return;
  var calm = false; try { calm = matchMedia("(prefers-reduced-motion: reduce)").matches; } catch (e) {}

  var WIDE = ["p-james", "p-launch", "p-serge", "p-bakery", "p-car", "vsl-poster", "w-james-intro", "w-james-vsl", "academy/ep01", "academy/ep02", "academy/ep03", "academy/ep04", "academy/ep05"].map(function (n) { return ["../media/" + n + ".jpg", "w"]; });
  var TALL = ["w-lennard", "r-1", "r-4", "t-james", "t-launch", "t-reel"].map(function (n) { return ["../media/" + n + ".jpg", "t"]; });
  var APP = ["app-editor-dark", "app-edits", "app-styles", "app-performance", "app-planner", "app-scripts", "app-reports", "app-brief"].map(function (n) { return ["../img/" + n + ".jpg", "w"]; });
  var ALL = []; var a = WIDE.concat(APP), i;
  for (i = 0; i < a.length; i++) { ALL.push(a[i]); if (i % 2 === 0) ALL.push(TALL[(i / 2) % TALL.length]); }

  var css = "" +
    "#chi{position:fixed;inset:0;z-index:99999;background:#050506;overflow:hidden;perspective:900px;perspective-origin:50% 50%;color:#fff;font-family:inherit;transition:opacity .55s ease;touch-action:none;cursor:default}" +
    "#chi.out{opacity:0;pointer-events:none}" +
    "#chi .chi-stage{position:absolute;left:50%;top:50%;width:0;height:0;transform-style:preserve-3d;will-change:transform}" +
    "#chi .chi-col{position:absolute;left:-115px;top:-1400px;width:230px;height:2800px;transform-style:preserve-3d;overflow:hidden;-webkit-mask-image:linear-gradient(#0000,#000 14%,#000 86%,#0000);mask-image:linear-gradient(#0000,#000 14%,#000 86%,#0000)}" +
    "#chi .chi-track{display:grid;gap:22px;will-change:transform;animation:chi-up linear infinite}" +
    "#chi .chi-col.dn .chi-track{animation-name:chi-dn}" +
    "#chi.paused .chi-track{animation-play-state:paused}" +
    "#chi .chi-t{width:230px;border-radius:16px;overflow:hidden;background:#111113;box-shadow:0 0 0 1px rgba(255,255,255,.07),0 18px 40px rgba(0,0,0,.5)}" +
    "#chi .chi-t.w{aspect-ratio:16/10}#chi .chi-t.t{aspect-ratio:9/16}" +
    "#chi .chi-t img{display:block;width:100%;height:100%;object-fit:cover;filter:brightness(.62) saturate(.85) contrast(1.05)}" +
    "@keyframes chi-up{from{transform:translateY(0)}to{transform:translateY(-50%)}}" +
    "@keyframes chi-dn{from{transform:translateY(-50%)}to{transform:translateY(0)}}" +
    "#chi .chi-veil{position:absolute;inset:0;background:radial-gradient(42vmin 34vmin at 50% 50%,rgba(5,5,6,.94),rgba(5,5,6,.72) 55%,rgba(5,5,6,0) 100%),radial-gradient(120% 90% at 50% 50%,rgba(5,5,6,0) 55%,rgba(5,5,6,.85) 100%);pointer-events:none}" +
    "#chi .chi-mid{position:absolute;inset:0;display:grid;place-content:center;justify-items:center;gap:18px;text-align:center;padding:24px;will-change:transform,opacity}" +
    "#chi .chi-name{margin:0;font-size:clamp(44px,8vw,104px);line-height:.95;letter-spacing:-.045em;font-weight:400;color:rgba(255,255,255,.72)}" +
    "#chi .chi-name b{font-weight:700;color:#fff}" +
    "#chi .chi-sub{margin:0;font-size:clamp(14px,1.5vw,17px);color:rgba(255,255,255,.6)}" +
    "#chi .chi-go{all:unset;box-sizing:border-box;cursor:pointer;margin-top:8px;padding:14px 30px;border-radius:999px;background:#fff;color:#09090a;font-size:15.5px;font-weight:600;letter-spacing:-.01em;box-shadow:0 10px 40px rgba(255,255,255,.14);transition:transform .2s cubic-bezier(.23,1,.32,1),box-shadow .2s}" +
    "#chi .chi-go:hover{transform:translateY(-1px) scale(1.03);box-shadow:0 14px 50px rgba(255,255,255,.22)}" +
    "#chi .chi-go:focus-visible,#chi .chi-pause:focus-visible{outline:2px solid #fff;outline-offset:3px}" +
    "#chi .chi-hint{position:absolute;left:0;right:0;bottom:22px;text-align:center;font-size:12.5px;color:rgba(255,255,255,.45);pointer-events:none}" +
    "#chi .chi-pause{all:unset;box-sizing:border-box;cursor:pointer;position:absolute;left:20px;bottom:16px;padding:7px 12px;border-radius:999px;font-size:12.5px;color:rgba(255,255,255,.6);border:1px solid rgba(255,255,255,.16);background:rgba(10,10,11,.6)}" +
    "@media (max-width:640px){#chi .chi-hint{bottom:58px}}" +
    "@media (prefers-reduced-motion:reduce){#chi .chi-track{animation:none}}";

  function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; }

  function build() {
    if (document.getElementById("chi")) return;
    var st = el("style"); st.id = "chi-css"; st.textContent = css; document.head.appendChild(st);
    var root = el("div"); root.id = "chi"; root.setAttribute("role", "dialog"); root.setAttribute("aria-label", "TheCreatorHub");
    var stage = el("div", "chi-stage"); var cols = []; var N = 9, R = 1150, STEP = 15.5, k = 0;
    for (var c = 0; c < N; c++) {
      var col = el("div", "chi-col" + (c % 2 ? " dn" : "")), track = el("div", "chi-track"); var mine = [];
      for (var j = 0; j < 7; j++) { mine.push(ALL[(k * 5 + c * 3) % ALL.length]); k++; }
      mine.concat(mine).forEach(function (m) { var t = el("div", "chi-t " + m[1]), im = el("img"); im.src = m[0]; im.alt = ""; im.decoding = "async"; im.draggable = false; t.appendChild(im); track.appendChild(t); });
      track.style.animationDuration = (70 + ((c * 37) % 5) * 11) + "s"; track.style.animationDelay = (-c * 9) + "s";
      col.appendChild(track); stage.appendChild(col); cols.push(col);
    }
    var mid = el("div", "chi-mid"); var name = el("h1", "chi-name"); name.appendChild(document.createTextNode("The")); name.appendChild(el("b", "", "Creator")); name.appendChild(document.createTextNode("Hub"));
    var go = el("button", "chi-go", "Enter"); go.type = "button"; go.id = "chi-go";
    mid.appendChild(name); mid.appendChild(el("p", "chi-sub", "Plan, script and edit. Everything a creator needs, in one place.")); mid.appendChild(go);
    var pause = el("button", "chi-pause", "Pause motion"); pause.type = "button"; pause.id = "chi-pause";
    root.appendChild(stage); root.appendChild(el("div", "chi-veil")); root.appendChild(mid);
    root.appendChild(el("div", "chi-hint", calm ? "Press Enter to go in" : "Move to look around · scroll to go in")); if (!calm) root.appendChild(pause);
    document.body.appendChild(root);

    var mx = 0, my = 0, cx = 0, cy = 0, p = 0, target = 0, done = false, raf = 0, paused = false;
    function place() {
      var e = p * p * (3 - 2 * p);   // eased
      stage.style.transform = "translateZ(" + (e * 1500).toFixed(1) + "px) rotateX(" + (cy * 6).toFixed(2) + "deg) rotateY(" + (cx * -13).toFixed(2) + "deg)";
      for (var c = 0; c < N; c++) { var off = c - (N - 1) / 2; cols[c].style.transform = "rotateY(" + (off * STEP * (1 + e * 0.9)).toFixed(2) + "deg) translateZ(" + (-R + (off === 0 ? e * -900 : 0)).toFixed(1) + "px)"; cols[c].style.opacity = off === 0 ? String(Math.max(0, 1 - e * 2.2)) : "1"; }
      mid.style.opacity = String(Math.max(0, 1 - e * 1.8)); mid.style.transform = "scale(" + (1 + e * 0.5).toFixed(3) + ")";
    }
    function tick() {
      raf = 0; if (done) return;
      cx += (mx - cx) * 0.06; cy += (my - cy) * 0.06; p += (target - p) * 0.09;
      if (target >= 1 && p > 0.985) { close(); return; }
      place();
      if (Math.abs(mx - cx) > 0.001 || Math.abs(my - cy) > 0.001 || Math.abs(target - p) > 0.001) raf = requestAnimationFrame(tick);
    }
    var bail = 0;
    function kick() { if (!raf && !done) raf = requestAnimationFrame(tick); if (target >= 1 && !bail) bail = setTimeout(close, 1800); }   // never leave anyone stuck behind the wall
    function close() {
      if (done) return; done = true; root.classList.add("out");
      window.removeEventListener("keydown", onKey, true);
      setTimeout(function () { if (root.parentNode) root.parentNode.removeChild(root); if (st.parentNode) st.parentNode.removeChild(st); }, 600);
    }
    function enter() { if (calm) { close(); return; } target = 1; kick(); }
    function onKey(e) { if (e.key === "Enter" || e.key === " " || e.key === "ArrowDown" || e.key === "Escape") { e.preventDefault(); e.stopPropagation(); enter(); } }
    go.addEventListener("click", enter);
    pause.addEventListener("click", function () { paused = !paused; root.classList.toggle("paused", paused); pause.textContent = paused ? "Play motion" : "Pause motion"; if (paused) { mx = 0; my = 0; kick(); } });
    window.addEventListener("keydown", onKey, true);
    if (!calm) {
      root.addEventListener("pointermove", function (e) { if (paused || e.pointerType === "touch") return; mx = (e.clientX / innerWidth) * 2 - 1; my = (e.clientY / innerHeight) * 2 - 1; kick(); });
      root.addEventListener("wheel", function (e) { e.preventDefault(); if (target >= 1) return; target = Math.max(0, Math.min(1, target + e.deltaY / 900)); if (target > 0.6) target = 1; kick(); }, { passive: false });
      var ty0 = null, t0 = 0;
      root.addEventListener("touchstart", function (e) { ty0 = e.touches[0].clientY; t0 = target; }, { passive: true });
      root.addEventListener("touchmove", function (e) { if (ty0 === null || target >= 1) return; target = Math.max(0, Math.min(1, t0 + (ty0 - e.touches[0].clientY) / 420)); if (target > 0.55) target = 1; kick(); }, { passive: true });
      root.addEventListener("touchend", function () { ty0 = null; if (target < 1) { target = 0; kick(); } });
    }
    place(); try { go.focus({ preventScroll: true }); } catch (e) {}
  }
  if (document.body) build(); else document.addEventListener("DOMContentLoaded", build);
})();
