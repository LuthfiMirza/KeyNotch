export const chapters = [
  { id: 'music' },
  { id: 'lyrics' },
  { id: 'vol' },
  { id: 'mag' },
  { id: 'shelf' },
  { id: 'daily' },
  { id: 'full' },
] as const;

export type ChapterId = typeof chapters[number]['id'];
