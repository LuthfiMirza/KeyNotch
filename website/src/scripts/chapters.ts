export const chapters = [
  { id: 'music', width: 330, height: 106, radius: 28 },
  { id: 'lyrics', width: 360, height: 126, radius: 30 },
  { id: 'vol', width: 300, height: 36, radius: 14 },
  { id: 'mag', width: 300, height: 36, radius: 14 },
  { id: 'shelf', width: 380, height: 138, radius: 30 },
  { id: 'daily', width: 340, height: 108, radius: 28 },
  { id: 'full', width: 140, height: 27, radius: 9 },
] as const;

export type ChapterId = typeof chapters[number]['id'];
