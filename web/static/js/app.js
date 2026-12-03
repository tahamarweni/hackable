// Cascade Mirror — cosmetic front-end touches.
(function () {
  // live request counter
  var el = document.getElementById("req-counter");
  if (el) {
    var n = 4210884;
    setInterval(function () { n += Math.floor(Math.random() * 40) + 5; el.textContent = n.toLocaleString(); }, 1200);
  }
  // count-up stats
  document.querySelectorAll("[data-count]").forEach(function (s) {
    var to = +s.getAttribute("data-count"), t0 = performance.now() + 150, dur = 1400;
    function tick(now) {
      var p = Math.min(Math.max((now - t0) / dur, 0), 1), e = 1 - Math.pow(1 - p, 3);
      s.textContent = Math.floor(to * e).toLocaleString();
      if (p < 1) requestAnimationFrame(tick); else s.textContent = to.toLocaleString();
    }
    requestAnimationFrame(tick);
  });
})();
