import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://keynotch.luthfimirza.cloud',
  output: 'static',
  i18n: {
    defaultLocale: 'en',
    locales: ['en', 'id'],
    routing: { prefixDefaultLocale: false },
  },
});
