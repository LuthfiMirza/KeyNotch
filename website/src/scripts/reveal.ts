import gsap from 'gsap';

export function revealHome() {
  const marquee = { trigger: '.marquee', start: 'top bottom', end: 'bottom top', scrub: true };
  gsap.fromTo('.mq1', { xPercent: 0 }, { xPercent: -28, ease: 'none', scrollTrigger: marquee });
  gsap.fromTo('.mq2', { xPercent: -28 }, { xPercent: 0, ease: 'none', scrollTrigger: marquee });

  for (const card of gsap.utils.toArray<HTMLElement>('.bento .card')) {
    gsap.from(card, {
      y: 48,
      opacity: 0.35,
      duration: 0.65,
      ease: 'power3.out',
      scrollTrigger: { trigger: card, start: 'top 92%', once: true },
    });
  }
}
