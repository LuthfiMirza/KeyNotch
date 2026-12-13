import type { ChapterId } from '../../scripts/chapters';

export const tabs = ['Controls', 'Music', 'Reminders', 'Devices', 'Shelf', 'AI', 'Widgets', 'Tasks'] as const;
export type Tab = typeof tabs[number];
// Same names as IslandTab.title in the app. Widgets and Tasks are off until enabled in Settings.
export const tabTitles: Record<Tab, string> = {
  Controls: 'Kontrol', Music: 'Musik', Reminders: 'Catatan', Devices: 'Perangkat',
  Shelf: 'Shelf', AI: 'AI', Widgets: 'Widget', Tasks: 'Tugas',
};
export const optionalTabs: readonly Tab[] = ['Widgets', 'Tasks'];
export type State = ChapterId | 'collapsed' | 'reminders' | 'devices' | 'ai' | 'widgets' | 'tasks';

const expanded = { width: 540, height: 282, radius: 24, shoulder: 9 };
export const geometry = {
  collapsed: { width: 300, height: 36, radius: 18, shoulder: 7 },
  music: { ...expanded, height: 204 },
  lyrics: { ...expanded, width: 680, height: 204 },
  vol: { width: 280, height: 46, radius: 20, shoulder: 7 },
  mag: { width: 370, height: 52, radius: 22, shoulder: 8 },
  shelf: expanded,
  daily: expanded,
  full: { width: 180, height: 4, radius: 2, shoulder: 0 },
  reminders: expanded,
  devices: expanded,
  ai: expanded,
  widgets: expanded,
  tasks: expanded,
} satisfies Record<State, typeof expanded>;

export const tabStates = ['daily', 'music', 'reminders', 'devices', 'shelf', 'ai', 'widgets', 'tasks'] as const satisfies readonly State[];

export function notchPath({ width: w, height: h, radius, shoulder }: typeof expanded) {
  const r = Math.min(radius, w / 2, h);
  const s = Math.min(shoulder, r * 0.45, h * 0.22);
  if (h <= 6) {
    return `M2 0H${w - 2}a2 2 0 0 1 0 4H2a2 2 0 0 1 0 -4Z`;
  }

  // Same tangent control points and shoulder clamp as NotchShape.swift.
  const k = 0.55228475;
  const right = w - s;
  const bottom = h - r;
  return [
    `M0 0H${w}`,
    `C${w - s * k} 0 ${right} ${s * (1 - k)} ${right} ${s}`,
    `V${bottom}`,
    `C${right} ${h - r * (1 - k)} ${right - r * (1 - k)} ${h} ${right - r} ${h}`,
    `H${s + r}`,
    `C${s + r * (1 - k)} ${h} ${s} ${h - r * (1 - k)} ${s} ${bottom}`,
    `V${s}`,
    `C${s} ${s * (1 - k)} ${s * k} 0 0 0Z`,
  ].join(' ');
}
