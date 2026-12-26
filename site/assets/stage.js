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
  // The first scene is the one already under the middle of the screen (the
  // browser may have restored the position), and it is shown at once.
  const under = pages.findIndex((page) => page.getBoundingClientRect().bottom > window.innerHeight / 2);
  show(under === -1 ? pages.length - 1 : under);
  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) show(pages.indexOf(entry.target));
      }
    },
    { threshold: 0.55 },
  );
  pages.forEach((page) => observer.observe(page));
  // Transitions start only after the page has loaded and settled. Adding the
  // stage stacks every chapter; with transitions on, they are all seen fading
  // out over one another.
  const settle = () =>
    requestAnimationFrame(() => requestAnimationFrame(() => root.classList.add('stage-ready')));
  if (document.readyState === 'complete') settle();
  else window.addEventListener('load', settle, { once: true });
})();
