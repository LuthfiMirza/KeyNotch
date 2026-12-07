import { defineConfig } from 'astro/config';
import sitemap from '@astrojs/sitemap';

export default defineConfig({
  site: 'https://keynotch.luthfimirza.cloud',
  output: 'static',
  integrations: [sitemap({
    i18n: { defaultLocale: 'en', locales: { en: 'en', id: 'id' } },
  })],
  i18n: {
    defaultLocale: 'en',
    locales: ['en', 'id'],
    routing: { prefixDefaultLocale: false },
  },
});
