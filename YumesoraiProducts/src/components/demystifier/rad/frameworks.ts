/** Visual skin — controls how the phone preview renders each element type. */
export interface FrameworkSkin {
  // Card
  cardRadius: number;
  cardBorder: boolean;
  cardShadow: string;
  cardPadding: number;
  cardHeaderSeparator: boolean;     // Ant Design shows a thin line between card header / content
  // Button
  btnRadius: number;
  btnHeight: number;                // px
  btnShadow: string;
  btnUppercase: boolean;
  // List item
  listRadius: number;
  listSeparator: 'bottom-line' | 'rounded-gap' | 'bordered';
  listChevron: boolean;
  listIconContainer: boolean;       // wrap icon in a rounded container
  listIconContainerRadius: number;
  listItemPaddingY: number;
  // Header / Toolbar
  headerAlign: 'left' | 'center';
  headerBorder: boolean;
  headerToolbarBg: boolean;
  headerBlur: boolean;              // translucent blur effect
  headerTitleSize: number;
  headerPaddingY: number;
  backIcon: string;
  backIconContained: boolean;       // back icon in a rounded pill/box
  moreIcon: string;                 // right-side menu icon
  // Search
  searchRadius: number;
  searchHeight: number;
  searchBorder: boolean;
  searchIconSide: 'left' | 'right';
  // Input
  inputRadius: number;
  inputBorderStyle: 'all' | 'bottom';
  inputHeight: number;
  // Bottom nav
  navHeight: number;
  navBlur: boolean;
  navTopBorder: boolean;
  navActiveIndicator: 'glow' | 'top-bar' | 'dot';
  navIconSize: number;
  navLabelSize: number;
  // Toggle / Segmented
  segmentRadius: number;
  segmentPill: boolean;
  segmentHeight: number;
  // Image placeholder
  placeholderRadius: number;
  // Avatar card
  avatarSize: number;
  avatarRadius: number;             // 9999 = circle
  // Badge
  badgeRadius: number;
  badgePaddingX: number;
  // Divider
  dividerInset: number;             // left/right margin
}

export interface Framework {
  id: string;
  label: string;
  description: string;
  icon: string;
  previewType: 'stackblitz' | 'snack' | 'expo-local';
  skin: FrameworkSkin;
}

/* ── Ionic: iOS-native, translucent, spacious, rounded ── */
const IONIC_SKIN: FrameworkSkin = {
  cardRadius: 16,
  cardBorder: false,
  cardShadow: '0 2px 8px rgba(0,0,0,0.15)',
  cardPadding: 16,
  cardHeaderSeparator: false,
  btnRadius: 12,
  btnHeight: 48,
  btnShadow: '0 2px 12px rgba(0,0,0,0.15)',
  btnUppercase: false,
  listRadius: 0,
  listSeparator: 'bottom-line',
  listChevron: true,
  listIconContainer: true,
  listIconContainerRadius: 8,
  listItemPaddingY: 14,
  headerAlign: 'center',
  headerBorder: true,
  headerToolbarBg: true,
  headerBlur: true,
  headerTitleSize: 17,
  headerPaddingY: 12,
  backIcon: '\u2039',
  backIconContained: false,
  moreIcon: '\u22EF',
  searchRadius: 9999,
  searchHeight: 36,
  searchBorder: false,
  searchIconSide: 'left',
  inputRadius: 0,
  inputBorderStyle: 'bottom',
  inputHeight: 44,
  navHeight: 56,
  navBlur: true,
  navTopBorder: true,
  navActiveIndicator: 'glow',
  navIconSize: 22,
  navLabelSize: 10,
  segmentRadius: 9999,
  segmentPill: true,
  segmentHeight: 32,
  placeholderRadius: 12,
  avatarSize: 48,
  avatarRadius: 9999,
  badgeRadius: 9999,
  badgePaddingX: 8,
  dividerInset: 0,
};

/* ── Ant Design: Enterprise, structured, bordered, compact ── */
const ANTD_SKIN: FrameworkSkin = {
  cardRadius: 8,
  cardBorder: true,
  cardShadow: '0 1px 2px rgba(0,0,0,0.04)',
  cardPadding: 12,
  cardHeaderSeparator: true,
  btnRadius: 6,
  btnHeight: 36,
  btnShadow: '0 1px 2px rgba(0,0,0,0.05)',
  btnUppercase: false,
  listRadius: 6,
  listSeparator: 'bordered',
  listChevron: false,
  listIconContainer: true,
  listIconContainerRadius: 6,
  listItemPaddingY: 10,
  headerAlign: 'left',
  headerBorder: true,
  headerToolbarBg: false,
  headerBlur: false,
  headerTitleSize: 15,
  headerPaddingY: 10,
  backIcon: '\u2190',
  backIconContained: true,
  moreIcon: '\u22EE',
  searchRadius: 6,
  searchHeight: 32,
  searchBorder: true,
  searchIconSide: 'right',
  inputRadius: 6,
  inputBorderStyle: 'all',
  inputHeight: 36,
  navHeight: 48,
  navBlur: false,
  navTopBorder: true,
  navActiveIndicator: 'top-bar',
  navIconSize: 18,
  navLabelSize: 9,
  segmentRadius: 4,
  segmentPill: false,
  segmentHeight: 28,
  placeholderRadius: 6,
  avatarSize: 40,
  avatarRadius: 9999,
  badgeRadius: 4,
  badgePaddingX: 6,
  dividerInset: 12,
};

/* ── Expo / React Native: Native mobile, elevated, spacious ── */
const EXPO_SKIN: FrameworkSkin = {
  cardRadius: 14,
  cardBorder: true,
  cardShadow: '0 2px 6px rgba(0,0,0,0.12)',
  cardPadding: 16,
  cardHeaderSeparator: false,
  btnRadius: 10,
  btnHeight: 44,
  btnShadow: '0 1px 4px rgba(0,0,0,0.1)',
  btnUppercase: false,
  listRadius: 10,
  listSeparator: 'rounded-gap',
  listChevron: false,
  listIconContainer: false,
  listIconContainerRadius: 0,
  listItemPaddingY: 13,
  headerAlign: 'left',
  headerBorder: false,
  headerToolbarBg: false,
  headerBlur: false,
  headerTitleSize: 18,
  headerPaddingY: 14,
  backIcon: '\u2190',
  backIconContained: false,
  moreIcon: '\u22EF',
  searchRadius: 10,
  searchHeight: 40,
  searchBorder: false,
  searchIconSide: 'left',
  inputRadius: 10,
  inputBorderStyle: 'all',
  inputHeight: 44,
  navHeight: 54,
  navBlur: false,
  navTopBorder: false,
  navActiveIndicator: 'dot',
  navIconSize: 20,
  navLabelSize: 9,
  segmentRadius: 10,
  segmentPill: false,
  segmentHeight: 34,
  placeholderRadius: 14,
  avatarSize: 48,
  avatarRadius: 14,
  badgeRadius: 9999,
  badgePaddingX: 8,
  dividerInset: 16,
};

export const FRAMEWORKS: Framework[] = [
  {
    id: 'ionic',
    label: 'Ionic React',
    description: 'Mobile-first cross-platform UI framework',
    icon: '\u26A1',
    previewType: 'stackblitz',
    skin: IONIC_SKIN,
  },
  {
    id: 'antd',
    label: 'Ant Design',
    description: 'Enterprise-class React UI component library',
    icon: '\u{1F41C}',
    previewType: 'stackblitz',
    skin: ANTD_SKIN,
  },
  {
    id: 'expo',
    label: 'Expo (React Native)',
    description: 'Native mobile app with React Native',
    icon: '\u{1F4F1}',
    previewType: 'expo-local',
    skin: EXPO_SKIN,
  },
];
