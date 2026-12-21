export interface VisualTheme {
  id: string;
  label: string;
  isDark: boolean;
  // surfaces
  phoneBg: string;
  surfaceBg: string;
  surfaceBorder: string;
  // text hierarchy
  textPrimary: string;
  textSecondary: string;
  textTertiary: string;
  textMuted: string;
  // accent
  accent: string;
  accentBg: string;
  accentBorder: string;
  accentText: string;
  // semantic
  successBadge: string;
  warningBadge: string;
  // structural
  divider: string;
  navBg: string;
  navBorder: string;
  notchBg: string;
  statusBarText: string;
}

export const VISUAL_THEMES: VisualTheme[] = [
  {
    id: 'midnight',
    label: 'Midnight',
    isDark: true,
    phoneBg: '#111823',
    surfaceBg: 'rgba(255,255,255,0.04)',
    surfaceBorder: 'rgba(255,255,255,0.08)',
    textPrimary: '#ffffff',
    textSecondary: 'rgba(255,255,255,0.6)',
    textTertiary: 'rgba(255,255,255,0.4)',
    textMuted: 'rgba(255,255,255,0.3)',
    accent: '#45c4b0',
    accentBg: 'rgba(69,196,176,0.1)',
    accentBorder: 'rgba(69,196,176,0.2)',
    accentText: '#0a0e14',
    successBadge: '#34d399',
    warningBadge: '#fbbf24',
    divider: 'rgba(255,255,255,0.06)',
    navBg: 'rgba(0,0,0,0.2)',
    navBorder: 'rgba(255,255,255,0.08)',
    notchBg: 'rgba(0,0,0,0.6)',
    statusBarText: 'rgba(255,255,255,0.6)',
  },
  {
    id: 'ocean',
    label: 'Ocean Blue',
    isDark: true,
    phoneBg: '#0f172a',
    surfaceBg: 'rgba(255,255,255,0.05)',
    surfaceBorder: 'rgba(255,255,255,0.1)',
    textPrimary: '#f1f5f9',
    textSecondary: 'rgba(241,245,249,0.6)',
    textTertiary: 'rgba(241,245,249,0.4)',
    textMuted: 'rgba(241,245,249,0.3)',
    accent: '#3b82f6',
    accentBg: 'rgba(59,130,246,0.1)',
    accentBorder: 'rgba(59,130,246,0.2)',
    accentText: '#ffffff',
    successBadge: '#34d399',
    warningBadge: '#fbbf24',
    divider: 'rgba(255,255,255,0.06)',
    navBg: 'rgba(0,0,0,0.3)',
    navBorder: 'rgba(255,255,255,0.1)',
    notchBg: 'rgba(0,0,0,0.6)',
    statusBarText: 'rgba(241,245,249,0.6)',
  },
  {
    id: 'sunset',
    label: 'Warm Sunset',
    isDark: true,
    phoneBg: '#1c1917',
    surfaceBg: 'rgba(255,255,255,0.05)',
    surfaceBorder: 'rgba(255,255,255,0.1)',
    textPrimary: '#fafaf9',
    textSecondary: 'rgba(250,250,249,0.6)',
    textTertiary: 'rgba(250,250,249,0.4)',
    textMuted: 'rgba(250,250,249,0.3)',
    accent: '#f97316',
    accentBg: 'rgba(249,115,22,0.1)',
    accentBorder: 'rgba(249,115,22,0.2)',
    accentText: '#ffffff',
    successBadge: '#34d399',
    warningBadge: '#fbbf24',
    divider: 'rgba(255,255,255,0.06)',
    navBg: 'rgba(0,0,0,0.3)',
    navBorder: 'rgba(255,255,255,0.1)',
    notchBg: 'rgba(0,0,0,0.6)',
    statusBarText: 'rgba(250,250,249,0.6)',
  },
  {
    id: 'forest',
    label: 'Forest',
    isDark: true,
    phoneBg: '#0f1a14',
    surfaceBg: 'rgba(255,255,255,0.04)',
    surfaceBorder: 'rgba(255,255,255,0.08)',
    textPrimary: '#f0fdf4',
    textSecondary: 'rgba(240,253,244,0.6)',
    textTertiary: 'rgba(240,253,244,0.4)',
    textMuted: 'rgba(240,253,244,0.3)',
    accent: '#22c55e',
    accentBg: 'rgba(34,197,94,0.1)',
    accentBorder: 'rgba(34,197,94,0.2)',
    accentText: '#0a0e14',
    successBadge: '#34d399',
    warningBadge: '#fbbf24',
    divider: 'rgba(255,255,255,0.06)',
    navBg: 'rgba(0,0,0,0.25)',
    navBorder: 'rgba(255,255,255,0.08)',
    notchBg: 'rgba(0,0,0,0.6)',
    statusBarText: 'rgba(240,253,244,0.6)',
  },
  {
    id: 'lavender',
    label: 'Lavender',
    isDark: true,
    phoneBg: '#1a1625',
    surfaceBg: 'rgba(255,255,255,0.04)',
    surfaceBorder: 'rgba(255,255,255,0.08)',
    textPrimary: '#f5f3ff',
    textSecondary: 'rgba(245,243,255,0.6)',
    textTertiary: 'rgba(245,243,255,0.4)',
    textMuted: 'rgba(245,243,255,0.3)',
    accent: '#a78bfa',
    accentBg: 'rgba(167,139,250,0.1)',
    accentBorder: 'rgba(167,139,250,0.2)',
    accentText: '#1a1625',
    successBadge: '#34d399',
    warningBadge: '#fbbf24',
    divider: 'rgba(255,255,255,0.06)',
    navBg: 'rgba(0,0,0,0.25)',
    navBorder: 'rgba(255,255,255,0.08)',
    notchBg: 'rgba(0,0,0,0.6)',
    statusBarText: 'rgba(245,243,255,0.6)',
  },
  {
    id: 'light',
    label: 'Light',
    isDark: false,
    phoneBg: '#ffffff',
    surfaceBg: 'rgba(0,0,0,0.03)',
    surfaceBorder: 'rgba(0,0,0,0.08)',
    textPrimary: '#1a1a1a',
    textSecondary: 'rgba(0,0,0,0.6)',
    textTertiary: 'rgba(0,0,0,0.4)',
    textMuted: 'rgba(0,0,0,0.3)',
    accent: '#45c4b0',
    accentBg: 'rgba(69,196,176,0.1)',
    accentBorder: 'rgba(69,196,176,0.2)',
    accentText: '#ffffff',
    successBadge: '#059669',
    warningBadge: '#d97706',
    divider: 'rgba(0,0,0,0.06)',
    navBg: 'rgba(0,0,0,0.03)',
    navBorder: 'rgba(0,0,0,0.08)',
    notchBg: 'rgba(0,0,0,0.1)',
    statusBarText: 'rgba(0,0,0,0.6)',
  },
];
