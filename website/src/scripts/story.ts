import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import Lenis from 'lenis';
import { chapters } from './chapters';
import { geometry } from '../components/home/notch';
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
  const navHeight = () => stage.closest('body')?.querySelector('header')?.getBoundingClientRect().height ?? 64;
  const startY = () => hero.offsetTop + hero.offsetHeight + 24;
  const notchY = () => stage.clientWidth < 700
    ? stage.clientHeight * 0.16
    : Math.max(24, (stage.clientHeight - 480) * 0.23);

  const timeline = gsap.timeline({
    paused: true,
    defaults: { ease: 'power2.inOut', immediateRender: false },
  });

  const view = (id: string) => `.fit [data-story-view="${id}"]`;
  let previous: keyof typeof geometry = 'collapsed';
  timeline.addLabel('hero')
    .fromTo('.fit', { y: startY }, { y: notchY, duration: 1.15, immediateRender: true }, 0)
    .to(hero, { y: -80, autoAlpha: 0, duration: 0.7 }, 0)
    .to('.glow', { opacity: 0, duration: 0.8 }, 0);

  for (const { id } of chapters) {
    const caption = `.chap[data-chapter="${id}"]`;
    const before = geometry[previous];
    const after = geometry[id];
    timeline.addLabel(id)
      .to(view(previous), { autoAlpha: 0, duration: 0.19 })
      .fromTo(`${view(id)} .notch`, {
        scaleX: before.width / after.width,
        scaleY: before.height / after.height,
      }, { scaleX: 1, scaleY: 1, duration: 0.35, ease: 'back.out(1.1)' }, '<')
      .to(view(id), { autoAlpha: 1, duration: 0.24 }, '<')
      .fromTo(caption, { y: 18 }, { autoAlpha: 1, y: 0, duration: 0.32 }, '<0.13');

    if (id === 'full') {
      timeline.to('.fit .video', { autoAlpha: 1, duration: 0.3 }, '<');
    }

    timeline.to({}, { duration: 0.7 })
      .to(caption, { autoAlpha: 0, duration: 0.24 });
    previous = id;
  }

  timeline.addLabel('outro')
    .to('.fit .video', { autoAlpha: 0, duration: 0.35 })
    .to(view('full'), { autoAlpha: 0, duration: 0.2 }, '<')
    .to(view('collapsed'), { autoAlpha: 1, duration: 0.25 }, '<0.13')
    .to('.fit', { y: startY, duration: 1 }, '<')
    .to('.glow', { opacity: 1, duration: 0.8 }, '<')
    .fromTo('.outro-copy', { y: 32 }, { autoAlpha: 1, y: 0, duration: 0.6 }, '-=0.5')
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
