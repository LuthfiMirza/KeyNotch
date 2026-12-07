import gsap from 'gsap';

export function revealHome() {
  const marquee = { trigger: '.marquee', start: 'top bottom', end: 'bottom top', scrub: true };
  gsap.fromTo('.mq1', { xPercent: 0 }, { xPercent: -28, ease: 'none', scrollTrigger: marquee });
  gsap.fromTo('.mq2', { xPercent: -28 }, { xPercent: 0, ease: 'none', scrollTrigger: marquee });

  for (const card of gsap.utils.toArray<HTMLElement>('.bento .card')) {
    gsap.from(card, {
      y: 48,
      immediateRender: false,
      duration: 0.65,
      ease: 'power3.out',
      scrollTrigger: { trigger: card, start: 'top 92%', once: true },
    });
  }

  gsap.from('.statement span', {
    opacity: 0.62,
    stagger: 0.08,
    ease: 'none',
    scrollTrigger: { trigger: '.statement', start: 'top 82%', end: 'bottom 50%', scrub: true },
  });
  gsap.from('.stat', {
    y: 35,
    immediateRender: false,
    stagger: 0.1,
    duration: 0.7,
    scrollTrigger: { trigger: '.stats', start: 'top 88%', once: true },
  });
  gsap.from('.home-cta h2, .home-cta p, .home-cta .hero-cta', {
    y: 35,
    immediateRender: false,
    stagger: 0.1,
    duration: 0.7,
    scrollTrigger: { trigger: '.home-cta', start: 'top 78%', once: true },
  });
}
