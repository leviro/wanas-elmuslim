// The home page's stage: one screen that changes as the day goes. Without this
// script, on very short screens, or with reduced motion, the chapters simply
// follow one another. It reads and sends nothing.
(() => {
  const pages = [...document.querySelectorAll('.page')];
  if (
    !pages.length ||
    !('IntersectionObserver' in window) ||
    window.innerHeight < 560 ||
    window.matchMedia('(prefers-reduced-motion: reduce)').matches
  ) {
    return;
  }
  const root = document.documentElement;
  let current = -1;
  const show = (index) => {
    if (index === current) return;
    current = index;
    pages.forEach((page, i) => page.classList.toggle('is-active', i === index));
    root.dataset.scene = String(index);
  };
  root.classList.add('stage');
  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) show(pages.indexOf(entry.target));
      }
    },
    { threshold: 0.55 },
  );
  pages.forEach((page) => observer.observe(page));
  // One frame later, so the first scene also arrives rather than appears.
  requestAnimationFrame(() => requestAnimationFrame(() => current === -1 && show(0)));
})();
