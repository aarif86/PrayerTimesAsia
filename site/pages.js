// Shared by every page of the website except the home page: the light and dark button, the gentle
// reveal while scrolling, and the back to top button. The page reads fine without it.
(function () {
  var root = document.documentElement, still = matchMedia('(prefers-reduced-motion: reduce)').matches;

  // Light and dark: the choice is kept on this device and shared with the home page.
  var btn = document.querySelector('.mode'), meta = document.querySelector('meta[name="theme-color"]');
  function paint() {
    var light = root.getAttribute('data-theme') === 'light';
    if (meta) meta.setAttribute('content', light ? '#ffffff' : '#000000');
    if (btn) btn.setAttribute('aria-pressed', light ? 'true' : 'false');
  }
  if (btn) btn.addEventListener('click', function () {
    var next = root.getAttribute('data-theme') === 'light' ? 'dark' : 'light';
    root.setAttribute('data-theme', next);
    try { localStorage.setItem('pta-theme', next); } catch (e) {}
    paint();
  });
  paint();

  // Reveal. Without IntersectionObserver, or with reduced motion on, everything simply shows.
  var items = [].slice.call(document.querySelectorAll('.rv'));
  if ('IntersectionObserver' in window && !still) {
    var io = new IntersectionObserver(function (es) {
      es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); } });
    }, { rootMargin: '0px 0px -6% 0px' });
    items.forEach(function (el) { io.observe(el); });
  } else items.forEach(function (el) { el.classList.add('in'); });

  // Back to top.
  var top = document.createElement('button');
  top.className = 'to-top'; top.type = 'button';
  top.setAttribute('aria-label', document.body.getAttribute('data-top') || 'Back to top');
  top.innerHTML = '<svg class="ring" viewBox="0 0 56 56" aria-hidden="true"><circle cx="28" cy="28" r="25"/><circle class="fill" cx="28" cy="28" r="25" pathLength="100"/></svg><svg class="arrow" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 19V6M6.5 11.5 12 6l5.5 5.5"/></svg>';
  document.body.appendChild(top);
  top.addEventListener('click', function () {
    scrollTo({ top: 0, behavior: still ? 'auto' : 'smooth' });
    var b = document.querySelector('a.brand'); if (b) b.focus({ preventScroll: true });
  });
  var fill = top.querySelector('.fill'), waiting = false;
  function draw() {
    waiting = false;
    var max = root.scrollHeight - innerHeight;
    top.classList.toggle('show', scrollY > 600);
    fill.style.strokeDashoffset = String(100 - (max > 0 ? Math.min(1, scrollY / max) : 0) * 100);
  }
  addEventListener('scroll', function () { if (!waiting) { waiting = true; requestAnimationFrame(draw); } }, { passive: true });
  draw();
})();
