/* The way in: TheCreatorHub in the middle of a curved wall of what it makes: every style, and finished work.
   The wall stands still. Move to turn it and look around, rest on a tile and it plays,
   scroll (or press Enter) and the wall flies past and the app is there.
   It stands on its own: it only adds one layer on top of the page and removes it again. */
(function () {
  "use strict";
  var h = location.hash || "";
  if (/access_token=|error=|error_description=/.test(h) || /[?&]nointro\b/.test(location.search)) return;
  var calm = false; try { calm = matchMedia("(prefers-reduced-motion: reduce)").matches; } catch (e) {}

  /* What is on the wall. A style with a clip in media/styles/<id>.mp4 goes in CLIPS and plays on hover;
     until then its drawn preview stands in. shape: t = upright, w = wide. */
  var CLIPS = {};   // e.g. {"clipping": true}
  var STYLES = [["youtube-classic-style", "YouTube Classic", "w"], ["sales-videos", "Sales Videos", "w"], ["clipping", "Clipping", "t"], ["ecom-v1", "Ecom V1", "t"], ["jake-hughes", "Jake Hughes", "t"], ["vox-style", "VOX Style", "t"], ["david-senra", "David Senra", "t"],
    ["bigcaps", "Big Caps", "t"], ["glass", "Apple UI", "t"], ["realestate", "Real Estate", "t"], ["rating", "Rating", "t"], ["versus", "Comparison", "t"], ["podcast", "Podcast", "t"], ["tutorial", "Tutorial", "t"], ["clean", "Clean", "t"], ["editorial", "Editorial", "t"], ["minimal", "Minimal", "t"]];
  var WORK = [{img:"../media/w-lennard.jpg", vid:"../media/w-lennard.mp4", shape:"t", name:"Reel"}, {img:"../media/w-james-vsl.jpg", vid:"../media/w-james-vsl.mp4", shape:"w", name:"Sales video"},
    {img:"../media/p-serge.jpg", shape:"w", name:"Finished edit"}, {img:"../media/p-bakery.jpg", shape:"w", name:"Finished edit"}, {img:"../media/p-car.jpg", shape:"w", name:"Finished edit"}, {img:"../media/p-launch.jpg", shape:"w", name:"Launch video"},
    {img:"../img/app-editor-dark.jpg", shape:"w", name:"Auto Editor"}];
  var ITEMS = [], i;
  for (i = 0; i < STYLES.length; i++) { ITEMS.push({style:STYLES[i][0], name:STYLES[i][1], shape:STYLES[i][2], tag:"Style"}); if (i % 3 === 1 && WORK[(i - 1) / 3]) ITEMS.push(WORK[(i - 1) / 3]); }
  for (i = 6; i < WORK.length; i++) ITEMS.push(WORK[i]);

  var css = "" +
    "#chi{position:fixed;inset:0;z-index:99999;background:#050506;overflow:hidden;color:#fff;font-family:inherit;transition:opacity .55s ease;touch-action:none;cursor:default}" +
    "#chi.out{opacity:0;pointer-events:none}" +
    "#chi .chi-stage{position:absolute;left:50%;top:50%;width:0;height:0;transform-style:preserve-3d;will-change:transform}" +
    "#chi .chi-col{position:absolute;left:0;top:0;transform-style:preserve-3d;display:flex;flex-direction:column;justify-content:center;gap:var(--gap)}" +
    "#chi .chi-t{position:relative;width:var(--w);border-radius:20px;overflow:hidden;background:#111113;box-shadow:0 0 0 1px rgba(255,255,255,.08),0 24px 60px rgba(0,0,0,.55);transition:transform .35s cubic-bezier(.23,1,.32,1),box-shadow .3s,filter .3s;filter:brightness(.7) saturate(.9);flex:none}" +
    "#chi .chi-t.w{aspect-ratio:16/9}#chi .chi-t.t{aspect-ratio:9/16}" +
    "#chi .chi-t:hover{filter:none;transform:scale(1.04);box-shadow:0 0 0 1px rgba(255,255,255,.3),0 30px 80px rgba(0,0,0,.7)}" +
    "#chi .chi-t img,#chi .chi-t video{position:absolute;inset:0;display:block;width:100%;height:100%;object-fit:cover}" +
    "#chi .chi-t video{opacity:0;transition:opacity .25s}#chi .chi-t.playing video{opacity:1}" +
    "#chi .chi-t .sv{position:absolute;inset:0;width:100%!important;height:100%!important;aspect-ratio:auto!important;border-radius:0!important}" +
    "#chi .chi-cap{position:absolute;left:0;right:0;bottom:0;padding:38px 16px 14px;display:flex;align-items:baseline;gap:8px;background:linear-gradient(transparent,rgba(0,0,0,.72));font-size:15px;font-weight:600;letter-spacing:-.01em;pointer-events:none}" +
    "#chi .chi-cap small{font-size:11px;font-weight:500;letter-spacing:.06em;text-transform:uppercase;color:rgba(255,255,255,.6)}" +
    "#chi .chi-veil{position:absolute;inset:0;background:radial-gradient(46vmin 30vmin at 50% 50%,rgba(5,5,6,.9),rgba(5,5,6,.6) 55%,rgba(5,5,6,0) 100%);pointer-events:none;transition:opacity .3s}" +
    "#chi .chi-mid{position:absolute;inset:0;display:grid;place-content:center;justify-items:center;gap:18px;text-align:center;padding:24px;will-change:transform,opacity;pointer-events:none}" +
    "#chi .chi-name{margin:0;font-size:clamp(44px,8vw,104px);line-height:.95;letter-spacing:-.045em;font-weight:500;color:#fff;text-shadow:0 4px 40px rgba(0,0,0,.8)}" +
    "#chi .chi-name b{font-weight:700;color:#fff}" +
    "#chi .chi-sub{margin:0;font-size:clamp(14px,1.5vw,17px);color:rgba(255,255,255,.7);text-shadow:0 2px 20px rgba(0,0,0,.9)}" +
    "#chi .chi-go{all:unset;box-sizing:border-box;pointer-events:auto;cursor:pointer;margin-top:8px;padding:14px 30px;border-radius:999px;background:#fff;color:#09090a;font-size:15.5px;font-weight:600;letter-spacing:-.01em;box-shadow:0 10px 40px rgba(255,255,255,.14);transition:transform .2s cubic-bezier(.23,1,.32,1),box-shadow .2s}" +
    "#chi .chi-go:hover{transform:translateY(-1px) scale(1.03);box-shadow:0 14px 50px rgba(255,255,255,.22)}" +
    "#chi .chi-go:focus-visible{outline:2px solid #fff;outline-offset:3px}" +
    "#chi .chi-hint{position:absolute;left:0;right:0;bottom:22px;text-align:center;font-size:12.5px;color:rgba(255,255,255,.5);pointer-events:none}";

  function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e; }

  function tile(it) {
    var t = el("div", "chi-t " + it.shape), vid = null;
    if (it.style && !CLIPS[it.style]) { var sv = el("span", "sv sv-" + it.style + (it.shape === "w" ? " wide" : "")); ["p", "a", "b", "c"].forEach(function (c) { sv.appendChild(el("i", c)); }); t.appendChild(sv); }
    else { var im = el("img"); im.src = it.style ? "../media/styles/" + it.style + ".jpg" : it.img; im.alt = ""; im.decoding = "async"; im.draggable = false; t.appendChild(im); }
    var src = it.style ? (CLIPS[it.style] ? "../media/styles/" + it.style + ".mp4" : "") : it.vid;
    if (src && !calm) {
      t.addEventListener("pointerenter", function () {
        if (!vid) { vid = el("video"); vid.muted = true; vid.loop = true; vid.playsInline = true; vid.preload = "auto"; vid.src = src; vid.addEventListener("playing", function () { t.classList.add("playing"); }); t.insertBefore(vid, t.lastChild); }
        var p = vid.play(); if (p && p.catch) p.catch(function () {});
      });
      t.addEventListener("pointerleave", function () { if (vid) { vid.pause(); t.classList.remove("playing"); } });
    }
    var cap = el("div", "chi-cap"); cap.appendChild(el("span", "", it.name)); if (it.tag) cap.appendChild(el("small", "", it.tag)); t.appendChild(cap);
    return t;
  }

  function build() {
    if (document.getElementById("chi")) return;
    var st = el("style"); st.id = "chi-css"; st.textContent = css; document.head.appendChild(st);
    var root = el("div"); root.id = "chi"; root.setAttribute("role", "dialog"); root.setAttribute("aria-label", "TheCreatorHub");
    var stage = el("div", "chi-stage"); var cols = [], N = 7, c;
    for (c = 0; c < N; c++) { var col = el("div", "chi-col"); stage.appendChild(col); cols.push(col); }
    // deal the tiles out so every column ends up about as tall as the others
    var tall = []; for (c = 0; c < N; c++) tall.push(0);
    ITEMS.forEach(function (it) { var k = 0; for (var j = 1; j < N; j++) if (tall[j] < tall[k]) k = j; tall[k] += it.shape === "t" ? 16 / 9 : 9 / 16; cols[k].appendChild(tile(it)); });
    for (c = 0; c < N; c++) { var n = 0; while (tall[c] < 4.6 && n < 8) { var more = ITEMS[(c * 5 + n * 3 + 2) % ITEMS.length]; tall[c] += more.shape === "t" ? 16 / 9 : 9 / 16; if (n % 2) cols[c].appendChild(tile(more)); else cols[c].insertBefore(tile(more), cols[c].firstChild); n++; } }
    var mid = el("div", "chi-mid"); var name = el("h1", "chi-name"); name.appendChild(document.createTextNode("The")); name.appendChild(el("b", "", "Creator")); name.appendChild(document.createTextNode("Hub"));
    var go = el("button", "chi-go", "Log in"); go.type = "button"; go.id = "chi-go";
    mid.appendChild(name); mid.appendChild(go);
    var veil = el("div", "chi-veil");
    root.appendChild(stage); root.appendChild(veil); root.appendChild(mid);
    root.appendChild(el("div", "chi-hint", calm ? "Press Enter to go in" : "Move to look around · rest on a tile to play it"));
    document.body.appendChild(root);

    var W = 300, R = 1100, STEP = 20, mx = 0, my = 0, cx = 0, cy = 0, p = 0, target = 0, done = false, raf = 0, bail = 0;
    function size() {
      var vw = innerWidth, vh = innerHeight; W = Math.max(210, Math.min(380, vw * 0.27)); R = Math.max(760, vw * 0.8); var P = R * 1.75;
      root.style.perspective = P.toFixed(0) + "px"; root.style.setProperty("--w", W.toFixed(0) + "px"); root.style.setProperty("--gap", (W * 0.11).toFixed(0) + "px");
      STEP = (W * 1.13 / R) * 180 / Math.PI;
      for (var c = 0; c < N; c++) { cols[c].style.left = (-W / 2).toFixed(0) + "px"; cols[c].style.height = "0px"; }
      place();
    }
    function place() {
      var e = p * p * (3 - 2 * p);   // eased
      stage.style.transform = "translateZ(" + (e * R * 1.7).toFixed(1) + "px) translateY(" + (cy * -14).toFixed(1) + "px) rotateX(" + (cy * 1.6).toFixed(2) + "deg) rotateY(" + (cx * 26).toFixed(2) + "deg)";
      for (var c = 0; c < N; c++) { var off = c - (N - 1) / 2; cols[c].style.transform = "rotateY(" + (off * STEP * (1 + e * 0.9)).toFixed(2) + "deg) translateZ(" + (-R + (off === 0 ? e * -R : 0)).toFixed(1) + "px)"; cols[c].style.opacity = off === 0 ? String(Math.max(0, 1 - e * 2.2)) : "1"; }
      mid.style.opacity = String(Math.max(0, 1 - e * 1.8)); mid.style.transform = "scale(" + (1 + e * 0.5).toFixed(3) + ")"; veil.style.opacity = mid.style.opacity;
    }
    function tick() {
      raf = 0; if (done) return;
      cx += (mx - cx) * 0.07; cy += (my - cy) * 0.07; p += (target - p) * 0.09;
      if (target >= 1 && p > 0.985) { close(); return; }
      place();
      if (Math.abs(mx - cx) > 0.001 || Math.abs(my - cy) > 0.001 || Math.abs(target - p) > 0.001) raf = requestAnimationFrame(tick);
    }
    function kick() { if (!raf && !done) raf = requestAnimationFrame(tick); if (target >= 1 && !bail) bail = setTimeout(close, 1800); }   // never leave anyone stuck behind the wall
    function close() {
      if (done) return; done = true; root.classList.add("out");
      window.removeEventListener("keydown", onKey, true); window.removeEventListener("resize", size);
      setTimeout(function () { if (root.parentNode) root.parentNode.removeChild(root); if (st.parentNode) st.parentNode.removeChild(st); }, 600);
    }
    function enter() { if (calm) { close(); return; } target = 1; kick(); }
    function onKey(e) { if (e.key === "Enter" || e.key === " " || e.key === "ArrowDown" || e.key === "Escape") { e.preventDefault(); e.stopPropagation(); enter(); } }
    go.addEventListener("click", enter);
    window.addEventListener("keydown", onKey, true); window.addEventListener("resize", size);
    if (!calm) {
      var pan = 0, ptr = 0;
      root.addEventListener("pointermove", function (e) { if (e.pointerType === "touch") return; ptr = (e.clientX / innerWidth) * 2 - 1; mx = Math.max(-1.25, Math.min(1.25, ptr + pan)); my = (e.clientY / innerHeight) * 2 - 1; kick(); });
      root.addEventListener("wheel", function (e) { e.preventDefault(); if (target >= 1) return;
        if (Math.abs(e.deltaX) > Math.abs(e.deltaY)) { pan = Math.max(-0.9, Math.min(0.9, pan + e.deltaX / 700)); mx = Math.max(-1.25, Math.min(1.25, ptr + pan)); }
        else { target = Math.max(0, Math.min(1, target + e.deltaY / 900)); if (target > 0.6) target = 1; }
        kick(); }, { passive: false });
      var tx0 = null, ty0 = null, t0 = 0, m0 = 0;
      root.addEventListener("touchstart", function (e) { tx0 = e.touches[0].clientX; ty0 = e.touches[0].clientY; t0 = target; m0 = mx; }, { passive: true });
      root.addEventListener("touchmove", function (e) { if (ty0 === null || target >= 1) return; var dx = e.touches[0].clientX - tx0, dy = ty0 - e.touches[0].clientY;
        if (Math.abs(dx) > Math.abs(dy)) mx = Math.max(-1, Math.min(1, m0 - dx / (innerWidth * 0.6))); else { target = Math.max(0, Math.min(1, t0 + dy / 420)); if (target > 0.55) target = 1; } kick(); }, { passive: true });
      root.addEventListener("touchend", function () { ty0 = null; if (target < 1) { target = 0; kick(); } });
    }
    size(); try { go.focus({ preventScroll: true }); } catch (e) {}
  }
  if (document.body) build(); else document.addEventListener("DOMContentLoaded", build);
})();
