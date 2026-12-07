import { defineCollection } from 'astro:content';
import { glob } from 'astro/loaders';
import { z } from 'astro/zod';

const localizedChanges = z.object({
  new: z.array(z.string()),
  improved: z.array(z.string()),
  fixed: z.array(z.string()),
});

const changelog = defineCollection({
  loader: glob({ pattern: '*.md', base: './src/content/changelog' }),
  schema: z.object({
    version: z.string().regex(/^v\d+\.\d+\.\d+$/),
    date: z.iso.date().optional(),
    en: localizedChanges,
    id: localizedChanges,
  }),
});

export const collections = { changelog };
