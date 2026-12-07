import { getRelativeLocaleUrl } from 'astro:i18n';
import en from './en';
import id from './id';

const dictionaries = { en, id };

export type Lang = keyof typeof dictionaries;
export type PagePath = '/' | '/download/' | '/whats-new/' | '/help/' | '/privacy/';

export function t(lang: Lang, key: keyof typeof en) {
  return dictionaries[lang][key];
}

export function localizedPath(lang: Lang, path: PagePath) {
  return getRelativeLocaleUrl(lang, path);
}
