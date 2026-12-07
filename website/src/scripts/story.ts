import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import Lenis from 'lenis';
import { chapters, type ChapterId } from './chapters';
import { revealHome } from './reveal';

gsap.registerPlugin(ScrollTrigger);

const story = document.querySelector<HTMLElement>('[data-story]');
const stage = story?.querySelector<HTMLElement>('.stage');
const hero = stage?.querySelector<HTMLElement>('.hero-copy');
const home = story?.closest('[data-home]');
const marquee = home?.querySelector('.marquee');

if (story && stage && hero) {
  const media = gsap.matchMedia(home ?? story);
  // The static cards remain usable if motion is disabled or the script is unavailable.
  media.add('(prefers-reduced-motion: no-preference) and (min-height: 540px) and (min-width: 320px)', (context) => {
    story.dataset.motion = '';
    const lenis = new Lenis({ lerp: 0.09 });
    const tick = (seconds: number) => lenis.raf(seconds * 1000);
    lenis.on('scroll', ScrollTrigger.update);
    gsap.ticker.add(tick);

    scrollStory(story, stage, hero);

    const observer = new IntersectionObserver((entries) => {
      if (entries.some((entry) => entry.isIntersecting)) {
        observer.disconnect();
        context.add(revealHome);
      }
    }, { rootMargin: '0px 0px 750px' });
    if (marquee) observer.observe(marquee);

    return () => {
      observer.disconnect();
      delete story.dataset.motion;
      gsap.ticker.remove(tick);
      lenis.destroy();
    };
  });
}

function scrollStory(story: HTMLElement, stage: HTMLElement, hero: HTMLElement) {
  const mobile = () => stage.clientWidth < 700;
  const navHeight = () => stage.closest('body')?.querySelector('header')?.getBoundingClientRect().height ?? 64;
  const fitScale = () => Math.min(
    stage.clientWidth * (mobile() ? 0.88 : 0.8) / 1100,
    stage.clientHeight * (mobile() ? 0.44 : 0.62) / 660,
  );
  const startY = () => Math.max(
    hero.offsetTop + hero.offsetHeight + 24,
    stage.clientHeight * 0.5,
  ) - stage.clientHeight / 2 + 330 * fitScale();
  const notchY = () => stage.clientHeight * 0.14 - stage.clientHeight / 2 + 316 * fitScale();
  const zoom = () => (mobile() ? stage.clientWidth * 0.92 : Math.min(stage.clientWidth * 0.6, 640)) / (380 * fitScale());

  gsap.set('.fit', { xPercent: -50, yPercent: -50 });
  gsap.set('.fit .laptop', { transformOrigin: '50% 14px' });
  gsap.from('.hero-copy h1', { y: 18, duration: 0.65, ease: 'power3.out' });
  gsap.from('.hero-copy p, .hero-copy .hero-cta', {
    y: 18, opacity: 0, duration: 0.8, stagger: 0.12, ease: 'power3.out',
  });
  gsap.from('.fit .lid', { y: 65, opacity: 0, duration: 1.1, ease: 'expo.out' });

  const timeline = gsap.timeline({
    paused: true,
    defaults: { ease: 'power2.inOut', immediateRender: false },
  });

  timeline.addLabel('hero')
    .fromTo('.fit', { scale: fitScale, y: startY }, { scale: fitScale, y: notchY, duration: 1.4, immediateRender: true }, 0)
    .fromTo('.fit .laptop', { scale: 1 }, { scale: zoom, duration: 1.4, immediateRender: true }, 0)
    .to(hero, { y: -80, autoAlpha: 0, duration: 0.7 }, 0)
    .to('.glow', { opacity: 0, duration: 0.8 }, 0)
    .to('.vig', { autoAlpha: 1, duration: 0.6 }, 0.9);

  const extras: Partial<Record<ChapterId, () => void>> = {
    music: () => {
      timeline.fromTo('.fit .music .prog i', { scaleX: 0.1 }, { scaleX: 0.58, duration: 1.2, ease: 'none' }, '<')
        .fromTo('.fit .wave i', { scaleY: 0.4 }, { scaleY: 1, stagger: 0.08, repeat: 3, yoyo: true, duration: 0.2 }, '<');
    },
    lyrics: () => {
      timeline.from('.fit .lyrics .cur span', { opacity: 0.5, stagger: 0.12, duration: 0.45 }, '<');
    },
    vol: () => {
      timeline.fromTo('.fit .vol .track i', { scaleX: 0.25 }, { scaleX: 0.85, duration: 0.9 }, '<');
    },
    mag: () => {
      const charge = { value: 0.61 };
      const text = stage.querySelector('.fit .pct');
      const format = new Intl.NumberFormat(document.documentElement.lang, { style: 'percent' });
      timeline.fromTo('.fit .mag .cell i', { scaleX: 0.61 }, { scaleX: 0.82, duration: 1, ease: 'none' }, '<')
        .to(charge, {
          value: 0.82,
          duration: 1,
          ease: 'none',
          onUpdate: () => { if (text) text.textContent = format.format(charge.value); },
        }, '<');
    },
    shelf: () => {
      timeline.fromTo('.fit .dropfile', { autoAlpha: 0, y: 210, rotate: -10 }, { autoAlpha: 1, y: 168, rotate: -4, duration: 0.3 }, '<')
        .to('.fit .dropfile', { y: 42, scale: 0.35, rotate: 0, autoAlpha: 0, duration: 0.5, ease: 'power2.in' })
        .to('.fit .shelf .zone', { autoAlpha: 0, duration: 0.15 }, '-=0.1')
        .fromTo('.fit .shelf .chip', { autoAlpha: 0, y: 10 }, { autoAlpha: 1, y: 0, stagger: 0.1, duration: 0.3 })
        .fromTo('.fit .shelf .acts span', { autoAlpha: 0, y: 6 }, { autoAlpha: 1, y: 0, stagger: 0.08, duration: 0.25 });
    },
  };

  for (const { id, width, height, radius } of chapters) {
    const caption = `.chap[data-chapter="${id}"]`;
    timeline.addLabel(id)
      .to('.fit .notch', {
        width,
        height: id === 'full' ? 22 : height,
        borderBottomLeftRadius: radius,
        borderBottomRightRadius: radius,
        duration: 0.68,
        ease: 'back.out(1.16)',
      })
      .fromTo(caption, { y: 30 }, { autoAlpha: 1, y: 0, duration: 0.45 }, '<0.3');

    if (id === 'full') {
      timeline.to('.fit .menubar, .fit .wins, .fit .dock', { autoAlpha: 0, duration: 0.4 }, '<')
        .to('.fit .video', { autoAlpha: 1, duration: 0.5 }, '<')
        .to('.fit .notch', { opacity: 0, duration: 0.25 }, '<')
        .to('.fit .video .bar i', { scaleX: 0.72, duration: 1.2, ease: 'none' }, '<')
        .fromTo('.fit .cursor', { autoAlpha: 0, x: 140, y: 230 }, { autoAlpha: 1, x: 24, y: 8, duration: 0.6 }, '<0.3')
        .to('.fit .notch', { height, opacity: 1, duration: 0.25, ease: 'back.out(2)' })
        .to('.fit .peek', { autoAlpha: 1, duration: 0.2 }, '<')
        .to({}, { duration: 0.55 })
        .to('.fit .notch', { height: 22, duration: 0.2 })
        .to(['.fit .cursor', '.fit .peek', caption], { autoAlpha: 0, duration: 0.3 }, '<');
      continue;
    }

    const view = `.fit .st.${id}`;
    timeline.to(view, { autoAlpha: 1, duration: 0.35 }, '<');
    extras[id]?.();
    timeline.to({}, { duration: 0.6 })
      .to([view, caption], { autoAlpha: 0, duration: 0.3 });
  }

  timeline.addLabel('outro')
    .to('.fit .video', { autoAlpha: 0, duration: 0.5 })
    .to('.fit .menubar, .fit .wins, .fit .dock', { autoAlpha: 1, duration: 0.4 }, '<')
    .to('.fit .laptop', { scale: 1, duration: 1.2 }, '<')
    .to('.fit', { y: startY, duration: 1.2 }, '<')
    .to('.vig', { autoAlpha: 0, duration: 0.6 }, '<')
    .to('.glow', { opacity: 1, duration: 0.8 }, '<')
    .fromTo('.outro-copy', { y: 40 }, { autoAlpha: 1, y: 0, duration: 0.6 }, '-=0.5')
    .to({}, { duration: 0.4 });

  const indicators = stage.querySelectorAll<HTMLElement>('[data-rail]');
  let active = '';
  timeline.eventCallback('onUpdate', () => {
    const label = timeline.currentLabel();
    if (label === active) return;
    active = label;
    for (const indicator of indicators) {
      indicator.classList.toggle('on', indicator.dataset.rail === (label === 'outro' ? 'full' : label));
    }
  });

  ScrollTrigger.create({
    animation: timeline,
    trigger: story,
    start: () => `top ${navHeight()}px`,
    end: () => `+=${story.offsetHeight - stage.offsetHeight}`,
    scrub: 0.65,
    invalidateOnRefresh: true,
  });

  // HTML fragment navigation can run before the sticky story reserves its scroll distance.
  if (location.hash === '#features' && scrollY > 0) {
    document.getElementById('features')?.scrollIntoView();
  }
}
