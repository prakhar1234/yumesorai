'use client';

import React, { useState, useCallback, useRef, useEffect } from 'react';
import type { VisualTheme } from './themes';
import type { FrameworkSkin } from './frameworks';
import { PhoneIcon } from './phone-icons';
import { usePreviewInteraction } from './usePreviewInteraction';

export interface ScreenElement {
  type: 'status-bar' | 'header' | 'search' | 'card' | 'list-item' | 'tab-bar' | 'button' | 'text' | 'input' | 'image-placeholder' | 'divider' | 'bottom-nav';
  text?: string;
  subtext?: string;
  icon?: string;
  items?: { icon: string; label: string; active?: boolean; navigateTo?: string }[];
  badge?: string;
  variant?: string;
  navigateTo?: string;
}

export interface Screen {
  id: string;
  label: string;
  elements: ScreenElement[];
}

export interface AppConfig {
  appName: string;
  appSlug: string;
  primaryColor: string;
  themeId: string;
  framework: string;
}

/* ── Interactive sub-components (require hooks for local state) ── */

/** Tap-feedback wrapper — adds press scale/opacity to any child in preview mode. */
function Pressable({ children, onClick, className = '', style }: {
  children: React.ReactNode;
  onClick?: (e: React.MouseEvent) => void;
  className?: string;
  style?: React.CSSProperties;
}) {
  const [pressed, setPressed] = useState(false);
  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const handleDown = useCallback(() => {
    setPressed(true);
    if (timerRef.current) clearTimeout(timerRef.current);
    timerRef.current = setTimeout(() => setPressed(false), 180);
  }, []);

  return (
    <div
      className={className}
      onMouseDown={handleDown}
      onTouchStart={handleDown}
      onClick={onClick}
      style={{
        ...style,
        transform: pressed ? 'scale(0.97)' : 'scale(1)',
        opacity: pressed ? 0.75 : 1,
        transition: 'transform 160ms ease, opacity 160ms ease',
        cursor: 'pointer',
      }}
    >
      {children}
    </div>
  );
}

function PhoneButtonInteractive({ el, theme, skin, onResolveNav, onNavigate }: {
  el: ScreenElement; theme: VisualTheme; skin: FrameworkSkin;
  onResolveNav?: (elementOrText: ScreenElement | string | undefined) => string | null;
  onNavigate?: (screenId: string) => void;
}) {
  const isPrimary = el.variant === 'primary';
  const hoverBg = theme.isDark ? 'hover:bg-white/[0.04]' : 'hover:bg-black/[0.04]';
  const mx = 16;

  const handleClick = useCallback((e: React.MouseEvent) => {
    e.stopPropagation();
    if (onResolveNav && onNavigate) {
      const target = onResolveNav(el);
      if (target) onNavigate(target);
    }
  }, [el, onResolveNav, onNavigate]);

  return (
    <Pressable onClick={handleClick} style={{ marginLeft: mx, marginRight: mx, marginBottom: 8 }}>
      <div
        className={`w-full flex items-center justify-center font-semibold cursor-pointer ${isPrimary ? '' : hoverBg}`}
        style={{
          height: skin.btnHeight,
          borderRadius: skin.btnRadius,
          fontSize: 12,
          textTransform: skin.btnUppercase ? 'uppercase' : 'none',
          letterSpacing: skin.btnUppercase ? '0.06em' : '0.01em',
          ...(isPrimary
            ? { backgroundColor: theme.accent, color: theme.accentText, boxShadow: `${skin.btnShadow}, 0 0 0 0 transparent` }
            : { backgroundColor: theme.surfaceBg, color: theme.textSecondary, borderWidth: 1, borderColor: theme.surfaceBorder }),
        }}
      >
        {el.text}
      </div>
    </Pressable>
  );
}

function PhoneSegmentedInteractive({ el, theme, skin, mode }: { el: ScreenElement; theme: VisualTheme; skin: FrameworkSkin; mode: 'edit' | 'preview' }) {
  const options = el.text?.split('  /  ') || [];
  const [activeIndex, setActiveIndex] = useState(1);
  const mx = 16;
  const isPreview = mode === 'preview';

  return (
    <div
      className="flex items-center justify-center gap-0"
      style={{
        marginLeft: mx, marginRight: mx, marginBottom: 10,
        padding: 3,
        backgroundColor: theme.surfaceBg,
        borderWidth: 1,
        borderColor: theme.surfaceBorder,
        borderRadius: skin.segmentPill ? 9999 : skin.segmentRadius,
        height: skin.segmentHeight,
      }}
    >
      {options.map((opt, i) => {
        const isActive = isPreview ? i === activeIndex : i === 1;
        return (
          <span
            key={i}
            onClick={isPreview ? (e) => { e.stopPropagation(); setActiveIndex(i); } : undefined}
            className="flex-1 flex items-center justify-center"
            style={{
              fontSize: 10, fontWeight: isActive ? 600 : 500,
              height: '100%',
              borderRadius: skin.segmentPill ? 9999 : Math.max(skin.segmentRadius - 2, 2),
              color: isActive ? theme.accent : theme.textTertiary,
              backgroundColor: isActive ? theme.accentBg : 'transparent',
              transition: 'all 0.15s',
              cursor: isPreview ? 'pointer' : undefined,
            }}
          >
            {opt}
          </span>
        );
      })}
    </div>
  );
}

function PhoneInputInteractive({ el, theme, skin, inputValue, isFocused, onInputChange, onFocus, onBlur }: {
  el: ScreenElement; theme: VisualTheme; skin: FrameworkSkin;
  inputValue: string; isFocused: boolean;
  onInputChange: (value: string) => void;
  onFocus: () => void; onBlur: () => void;
}) {
  const nativeRef = useRef<HTMLInputElement | HTMLTextAreaElement>(null);
  const mx = 16;
  const isTextarea = el.variant === 'textarea';
  const hasValue = inputValue.length > 0;

  const handleContainerClick = useCallback((e: React.MouseEvent) => {
    e.stopPropagation();
    nativeRef.current?.focus();
  }, []);

  return (
    <div style={{ marginLeft: mx, marginRight: mx, marginBottom: 10 }}>
      <div
        className="flex items-center relative"
        onClick={handleContainerClick}
        style={{
          height: isTextarea ? 64 : skin.inputHeight,
          paddingLeft: 10, paddingRight: 10,
          fontSize: 12,
          alignItems: isTextarea ? 'flex-start' : 'center',
          paddingTop: isTextarea ? 10 : 0,
          backgroundColor: skin.inputBorderStyle === 'bottom' ? 'transparent' : theme.surfaceBg,
          borderRadius: skin.inputRadius,
          cursor: 'text',
          ...(skin.inputBorderStyle === 'bottom'
            ? { borderBottomWidth: isFocused ? 2 : 1, borderColor: isFocused ? theme.accent : theme.surfaceBorder }
            : { borderWidth: isFocused ? 2 : 1, borderColor: isFocused ? theme.accent : theme.surfaceBorder }),
          transition: 'border-color 150ms ease',
        }}
      >
        {/* Themed display */}
        <span style={{ color: hasValue ? theme.textPrimary : theme.textMuted }}>
          {hasValue ? inputValue : el.text}
        </span>
        {isFocused && (
          <span
            className="ml-0.5 inline-block w-[1px] h-[14px]"
            style={{ backgroundColor: theme.accent, animation: 'phoneInputBlink 1s step-end infinite' }}
          />
        )}

        {/* Hidden native input */}
        {isTextarea ? (
          <textarea
            ref={nativeRef as React.RefObject<HTMLTextAreaElement>}
            value={inputValue}
            onChange={e => onInputChange(e.target.value)}
            onFocus={onFocus}
            onBlur={onBlur}
            style={{ position: 'absolute', opacity: 0, width: 0, height: 0, pointerEvents: 'none' }}
            tabIndex={-1}
          />
        ) : (
          <input
            ref={nativeRef as React.RefObject<HTMLInputElement>}
            type="text"
            value={inputValue}
            onChange={e => onInputChange(e.target.value)}
            onFocus={onFocus}
            onBlur={onBlur}
            style={{ position: 'absolute', opacity: 0, width: 0, height: 0, pointerEvents: 'none' }}
            tabIndex={-1}
          />
        )}
      </div>
      {isFocused && (
        <style>{`@keyframes phoneInputBlink { 50% { opacity: 0; } }`}</style>
      )}
    </div>
  );
}

/** Interactive search with real text entry + list-item filtering. */
function PhoneSearchInteractive({ el, theme, skin, searchValue, isFocused, onSearchChange, onFocus, onBlur }: {
  el: ScreenElement; theme: VisualTheme; skin: FrameworkSkin;
  searchValue: string; isFocused: boolean;
  onSearchChange: (value: string) => void;
  onFocus: () => void; onBlur: () => void;
}) {
  const nativeRef = useRef<HTMLInputElement>(null);
  const mx = 16;
  const hasValue = searchValue.length > 0;

  const handleContainerClick = useCallback((e: React.MouseEvent) => {
    e.stopPropagation();
    nativeRef.current?.focus();
  }, []);

  const handleClear = useCallback((e: React.MouseEvent) => {
    e.stopPropagation();
    onSearchChange('');
    nativeRef.current?.focus();
  }, [onSearchChange]);

  return (
    <div style={{ marginLeft: mx, marginRight: mx, marginBottom: 10 }}>
      <div
        className="flex items-center gap-2"
        onClick={handleContainerClick}
        style={{
          backgroundColor: theme.surfaceBg,
          borderWidth: skin.searchBorder ? 1 : 0,
          borderColor: isFocused ? theme.accent : theme.surfaceBorder,
          borderRadius: skin.searchRadius >= 9999 ? 9999 : skin.searchRadius,
          height: skin.searchHeight,
          paddingLeft: 10,
          paddingRight: 10,
          flexDirection: skin.searchIconSide === 'right' ? 'row-reverse' : 'row',
          cursor: 'text',
          transition: 'border-color 150ms ease',
        }}
      >
        <PhoneIcon name="search" color={isFocused ? theme.accent : theme.textMuted} size={14} strokeWidth={2.5} />
        <span className="text-[11px] flex-1" style={{ color: hasValue ? theme.textPrimary : theme.textMuted }}>
          {hasValue ? searchValue : el.text}
        </span>
        {hasValue && (
          <div
            onClick={handleClear}
            className="flex items-center justify-center shrink-0"
            style={{ width: 16, height: 16, borderRadius: 9999, backgroundColor: theme.textMuted + '30', cursor: 'pointer' }}
          >
            <PhoneIcon name="x" color={theme.textMuted} size={10} strokeWidth={2.5} />
          </div>
        )}
        {isFocused && !hasValue && (
          <span
            className="inline-block w-[1px] h-[12px]"
            style={{ backgroundColor: theme.accent, animation: 'phoneInputBlink 1s step-end infinite', marginLeft: -4 }}
          />
        )}

        {/* Hidden native input */}
        <input
          ref={nativeRef}
          type="text"
          value={searchValue}
          onChange={e => onSearchChange(e.target.value)}
          onFocus={onFocus}
          onBlur={onBlur}
          style={{ position: 'absolute', opacity: 0, width: 0, height: 0, pointerEvents: 'none' }}
          tabIndex={-1}
        />
      </div>
      {isFocused && (
        <style>{`@keyframes phoneInputBlink { 50% { opacity: 0; } }`}</style>
      )}
    </div>
  );
}

/* ── Element renderer ── */

interface ElementContentProps {
  el: ScreenElement;
  elIndex: number;
  screenId: string;
  theme: VisualTheme;
  skin: FrameworkSkin;
  mode: 'edit' | 'preview';
  allScreens: Screen[];
  currentScreenLabel: string;
  onNavigate?: (screenId: string) => void;
  onBack?: () => void;
  inputValue?: string;
  isFocused?: boolean;
  searchValue?: string;
  isSearchFocused?: boolean;
  onInputChange?: (value: string) => void;
  onFocus?: () => void;
  onBlur?: () => void;
  onSearchChange?: (value: string) => void;
  onSearchFocus?: () => void;
  onSearchBlur?: () => void;
  onResolveNav?: (elementOrText: ScreenElement | string | undefined) => string | null;
}

function PhoneElementContent({
  el, elIndex, screenId, theme, skin, mode, allScreens, currentScreenLabel,
  onNavigate, onBack, inputValue, isFocused, searchValue, isSearchFocused,
  onInputChange, onFocus, onBlur, onSearchChange, onSearchFocus, onSearchBlur, onResolveNav,
}: ElementContentProps) {
  const hoverBg = theme.isDark ? 'hover:bg-white/[0.04]' : 'hover:bg-black/[0.04]';
  const mx = 16; // standard side margin

  switch (el.type) {
    /* ── Status Bar ── */
    case 'status-bar':
      return (
        <div className="flex items-center justify-between px-5 pt-2 pb-1">
          <span className="text-[10px] font-semibold" style={{ fontFamily: "'SF Pro Text', -apple-system, sans-serif", color: theme.statusBarText }}>9:41</span>
          <div className="flex items-center gap-1.5">
            {/* Signal bars */}
            <svg width="16" height="10" viewBox="0 0 16 10" style={{ opacity: 0.6 }}>
              <rect x="0" y="7" width="3" height="3" rx="0.5" fill={theme.statusBarText} />
              <rect x="4" y="5" width="3" height="5" rx="0.5" fill={theme.statusBarText} />
              <rect x="8" y="2" width="3" height="8" rx="0.5" fill={theme.statusBarText} />
              <rect x="12" y="0" width="3" height="10" rx="0.5" fill={theme.statusBarText} />
            </svg>
            {/* WiFi */}
            <svg width="12" height="10" viewBox="0 0 24 20" fill="none" stroke={theme.statusBarText} strokeWidth="2.5" strokeLinecap="round" style={{ opacity: 0.6 }}>
              <path d="M1.5 5C6.5 1 17.5 1 22.5 5" /><path d="M5 9.5C8.5 6.5 15.5 6.5 19 9.5" /><path d="M8.5 13.5C10.5 12 13.5 12 15.5 13.5" /><circle cx="12" cy="17" r="1.5" fill={theme.statusBarText} stroke="none" />
            </svg>
            {/* Battery */}
            <svg width="22" height="10" viewBox="0 0 28 12" style={{ opacity: 0.6 }}>
              <rect x="0" y="0" width="24" height="12" rx="2.5" fill="none" stroke={theme.statusBarText} strokeWidth="1.5" />
              <rect x="2" y="2" width="18" height="8" rx="1" fill={theme.statusBarText} />
              <rect x="25" y="3.5" width="2.5" height="5" rx="1" fill={theme.statusBarText} />
            </svg>
          </div>
        </div>
      );

    /* ── Header / Toolbar ── */
    case 'header': {
      const isIonic = skin.headerAlign === 'center' && skin.headerBlur;
      const isAntd = skin.backIconContained;
      return (
        <div
          className="flex items-center"
          style={{
            paddingLeft: mx,
            paddingRight: mx,
            paddingTop: skin.headerPaddingY,
            paddingBottom: skin.headerPaddingY,
            borderBottomWidth: skin.headerBorder ? 1 : 0,
            borderColor: theme.divider,
            backgroundColor: skin.headerToolbarBg ? theme.navBg : 'transparent',
            position: 'relative',
            justifyContent: skin.headerAlign === 'center' ? 'center' : 'flex-start',
            gap: 10,
          }}
        >
          {/* Back button */}
          {el.icon && (
            <div
              className="absolute flex items-center justify-center"
              onClick={mode === 'preview' && onBack ? (e) => { e.stopPropagation(); onBack(); } : undefined}
              style={{
                left: mx,
                cursor: mode === 'preview' && onBack ? 'pointer' : undefined,
                ...(isAntd ? {
                  width: 28, height: 28, borderRadius: 6,
                  backgroundColor: theme.accentBg,
                  border: `1px solid ${theme.accentBorder}`,
                } : {}),
              }}
            >
              {isIonic
                ? <PhoneIcon name="chevron-left" color={theme.accent} size={20} strokeWidth={2.5} />
                : <PhoneIcon name="arrow-left" color={isAntd ? theme.accent : theme.textSecondary} size={isAntd ? 14 : 16} />
              }
            </div>
          )}

          {/* Title */}
          <span
            style={{
              fontSize: skin.headerTitleSize,
              fontWeight: isIonic ? 600 : 700,
              color: theme.textPrimary,
              letterSpacing: isIonic ? '0.3px' : undefined,
              ...(skin.headerAlign !== 'center' ? { marginLeft: el.icon ? (isAntd ? 36 : 28) : 0 } : {}),
            }}
          >
            {el.text}
          </span>

          {/* Right action */}
          {skin.headerAlign !== 'center' && (
            <div className="absolute" style={{ right: mx }}>
              <PhoneIcon
                name={skin.moreIcon === '\u22EE' ? 'more-vertical' : 'more-horizontal'}
                color={theme.textTertiary}
                size={16}
              />
            </div>
          )}
        </div>
      );
    }

    /* ── Search ── */
    case 'search': {
      if (mode === 'preview' && onSearchChange) {
        return (
          <PhoneSearchInteractive
            el={el} theme={theme} skin={skin}
            searchValue={searchValue ?? ''}
            isFocused={!!isSearchFocused}
            onSearchChange={onSearchChange}
            onFocus={onSearchFocus!}
            onBlur={onSearchBlur!}
          />
        );
      }
      return (
        <div style={{ marginLeft: mx, marginRight: mx, marginBottom: 10 }}>
          <div
            className="flex items-center gap-2"
            style={{
              backgroundColor: theme.surfaceBg,
              borderWidth: skin.searchBorder ? 1 : 0,
              borderColor: theme.surfaceBorder,
              borderRadius: skin.searchRadius >= 9999 ? 9999 : skin.searchRadius,
              height: skin.searchHeight,
              paddingLeft: 10,
              paddingRight: 10,
              flexDirection: skin.searchIconSide === 'right' ? 'row-reverse' : 'row',
            }}
          >
            <PhoneIcon name="search" color={theme.textMuted} size={14} strokeWidth={2.5} />
            <span className="text-[11px] flex-1" style={{ color: theme.textMuted }}>{el.text}</span>
          </div>
        </div>
      );
    }

    /* ── Card ── */
    case 'card': {
      const cardStyle: React.CSSProperties = {
        borderRadius: skin.cardRadius,
        boxShadow: skin.cardShadow !== 'none' ? skin.cardShadow : undefined,
        marginLeft: mx, marginRight: mx, marginBottom: 10,
      };

      const isPreview = mode === 'preview';

      /* Avatar variant */
      if (el.variant === 'avatar') {
        const handleAvatarNav = isPreview ? (e: React.MouseEvent) => {
          e.stopPropagation();
          if (onResolveNav && onNavigate) {
            const target = onResolveNav(el);
            if (target) onNavigate(target);
          }
        } : undefined;

        const avatarContent = (
          <div
            className="flex items-center gap-3"
            style={{
              ...cardStyle,
              ...(isPreview ? { marginLeft: 0, marginRight: 0 } : {}),
              padding: skin.cardPadding,
              backgroundColor: theme.surfaceBg,
              borderWidth: skin.cardBorder ? 1 : 0,
              borderColor: theme.surfaceBorder,
            }}
          >
            <div
              className="flex items-center justify-center shrink-0"
              style={{
                width: skin.avatarSize, height: skin.avatarSize,
                borderRadius: skin.avatarRadius >= 9999 ? 9999 : skin.avatarRadius,
                backgroundColor: theme.accentBg,
              }}
            >
              <span style={{ fontSize: 14, fontWeight: 700, color: theme.accent }}>{el.text}</span>
            </div>
            <div className="min-w-0">
              {el.subtext?.split('\n').map((line, i) => (
                <div key={i} style={{ fontSize: i === 0 ? 13 : 11, fontWeight: i === 0 ? 600 : 400, color: i === 0 ? theme.textPrimary : theme.textTertiary, marginTop: i > 0 ? 2 : 0 }}>{line}</div>
              ))}
            </div>
          </div>
        );
        return isPreview
          ? <Pressable onClick={handleAvatarNav} style={{ marginLeft: mx, marginRight: mx, marginBottom: 10 }}>{avatarContent}</Pressable>
          : avatarContent;
      }

      /* Toggle / Segmented variant */
      if (el.variant === 'toggle') {
        return <PhoneSegmentedInteractive el={el} theme={theme} skin={skin} mode={mode} />;
      }

      /* Standard / Accent card */
      const isAccent = el.variant === 'accent';

      const handleCardNav = isPreview ? (e: React.MouseEvent) => {
        e.stopPropagation();
        if (onResolveNav && onNavigate) {
          const target = onResolveNav(el);
          if (target) onNavigate(target);
        }
      } : undefined;

      const standardCardContent = (
        <div
          style={{
            ...cardStyle,
            ...(isPreview ? { marginLeft: 0, marginRight: 0 } : {}),
            padding: skin.cardPadding,
            backgroundColor: isAccent ? theme.accentBg : theme.surfaceBg,
            borderWidth: isAccent ? 1 : (skin.cardBorder ? 1 : 0),
            borderColor: isAccent ? theme.accentBorder : theme.surfaceBorder,
          }}
        >
          {/* Ant Design-style card header separator */}
          {skin.cardHeaderSeparator && !isAccent && (
            <>
              <div className="flex items-center justify-between" style={{ paddingBottom: 8, marginBottom: 8, borderBottomWidth: 1, borderColor: theme.divider }}>
                <span style={{ fontSize: 12, fontWeight: 600, color: theme.textPrimary }}>{el.text}</span>
                {el.badge && (
                  <span style={{ fontSize: 10, fontWeight: 700, color: theme.successBadge, backgroundColor: theme.successBadge + '1a', padding: '2px 6px', borderRadius: skin.badgeRadius }}>{el.badge}</span>
                )}
              </div>
              {el.subtext && <div style={{ fontSize: 11, color: theme.textTertiary, lineHeight: 1.5 }}>{el.subtext}</div>}
            </>
          )}
          {!skin.cardHeaderSeparator && (
            <>
              <div className="flex items-start justify-between">
                <span style={{ fontSize: 13, fontWeight: 600, color: isAccent ? theme.accent : theme.textPrimary }}>{el.text}</span>
                {el.badge && (
                  <span style={{ fontSize: 10, fontWeight: 700, color: theme.successBadge, backgroundColor: theme.successBadge + '1a', padding: '2px 6px', borderRadius: skin.badgeRadius }}>{el.badge}</span>
                )}
              </div>
              {el.subtext && <div style={{ fontSize: 11, marginTop: 4, color: theme.textTertiary }}>{el.subtext}</div>}
            </>
          )}
        </div>
      );
      return isPreview
        ? <Pressable onClick={handleCardNav} style={{ marginLeft: mx, marginRight: mx, marginBottom: 10 }}>{standardCardContent}</Pressable>
        : standardCardContent;
    }

    /* ── List Item ── */
    case 'list-item': {
      const isBordered = skin.listSeparator === 'bordered';
      const isBottomLine = skin.listSeparator === 'bottom-line';
      const isRounded = skin.listSeparator === 'rounded-gap';

      const itemStyle: React.CSSProperties = {
        display: 'flex', alignItems: 'center', gap: 10,
        paddingLeft: isBottomLine ? mx : 12,
        paddingRight: isBottomLine ? mx : 12,
        paddingTop: skin.listItemPaddingY,
        paddingBottom: skin.listItemPaddingY,
      };

      if (isRounded) {
        Object.assign(itemStyle, {
          marginLeft: mx, marginRight: mx, marginBottom: 4,
          borderRadius: skin.listRadius,
          backgroundColor: theme.surfaceBg,
        });
      } else if (isBordered) {
        Object.assign(itemStyle, {
          marginLeft: mx, marginRight: mx, marginBottom: 4,
          borderRadius: skin.listRadius,
          borderWidth: 1, borderColor: theme.divider,
        });
      } else {
        // bottom-line (Ionic)
        Object.assign(itemStyle, {
          borderBottomWidth: 1, borderColor: theme.divider,
        });
      }

      const listContent = (
        <div className={`${hoverBg} transition-colors cursor-pointer`} style={itemStyle}>
          {/* Icon */}
          {el.icon && (
            skin.listIconContainer ? (
              <div
                className="flex items-center justify-center shrink-0"
                style={{
                  width: 32, height: 32,
                  borderRadius: skin.listIconContainerRadius,
                  backgroundColor: theme.accentBg,
                }}
              >
                <PhoneIcon name={el.icon} color={theme.accent} size={16} />
              </div>
            ) : (
              <div className="flex items-center justify-center shrink-0" style={{ width: 20 }}>
                <PhoneIcon name={el.icon} color={theme.textTertiary} size={16} />
              </div>
            )
          )}

          {/* Text */}
          <div className="flex-1 min-w-0">
            <div style={{ fontSize: 12, fontWeight: 500, color: theme.textPrimary }}>{el.text}</div>
            {el.subtext && <div style={{ fontSize: 10, marginTop: 2, color: theme.textTertiary }}>{el.subtext}</div>}
          </div>

          {/* Badge */}
          {el.badge && (
            el.badge === '\u2713' || el.badge === 'check' ? (
              <div className="flex items-center justify-center" style={{ width: 20, height: 20, borderRadius: 9999, backgroundColor: theme.successBadge + '20' }}>
                <PhoneIcon name="check" color={theme.successBadge} size={12} strokeWidth={3} />
              </div>
            ) : el.badge === '\u25CF' || el.badge === 'circle-dot' ? (
              <div style={{ width: 8, height: 8, borderRadius: 9999, backgroundColor: theme.warningBadge }} />
            ) : (
              <span style={{ fontSize: 10, fontWeight: 600, color: theme.accent, backgroundColor: theme.accentBg, padding: `2px ${skin.badgePaddingX}px`, borderRadius: skin.badgeRadius }}>{el.badge}</span>
            )
          )}

          {/* Chevron (Ionic) */}
          {skin.listChevron && (
            <PhoneIcon name="chevron-right" color={theme.textMuted} size={14} />
          )}
        </div>
      );

      if (mode === 'preview') {
        const handleListNav = (e: React.MouseEvent) => {
          e.stopPropagation();
          if (onResolveNav && onNavigate) {
            const target = onResolveNav(el);
            if (target) onNavigate(target);
          }
        };
        return <Pressable onClick={handleListNav}>{listContent}</Pressable>;
      }
      return listContent;
    }

    /* ── Button ── */
    case 'button': {
      if (mode === 'preview') {
        return <PhoneButtonInteractive el={el} theme={theme} skin={skin} onResolveNav={onResolveNav} onNavigate={onNavigate} />;
      }
      const isPrimary = el.variant === 'primary';
      return (
        <div style={{ marginLeft: mx, marginRight: mx, marginBottom: 8 }}>
          <div
            className={`w-full flex items-center justify-center font-semibold transition-colors cursor-pointer ${isPrimary ? '' : hoverBg}`}
            style={{
              height: skin.btnHeight,
              borderRadius: skin.btnRadius,
              fontSize: 12,
              textTransform: skin.btnUppercase ? 'uppercase' : 'none',
              letterSpacing: skin.btnUppercase ? '0.06em' : '0.01em',
              ...(isPrimary
                ? {
                    backgroundColor: theme.accent,
                    color: theme.accentText,
                    boxShadow: `${skin.btnShadow}, 0 0 0 0 transparent`,
                  }
                : {
                    backgroundColor: theme.surfaceBg,
                    color: theme.textSecondary,
                    borderWidth: 1,
                    borderColor: theme.surfaceBorder,
                  }),
            }}
          >
            {el.text}
          </div>
        </div>
      );
    }

    /* ── Text ── */
    case 'text':
      return (
        <div style={{ marginLeft: mx, marginRight: mx, marginTop: el.variant === 'label' ? 12 : 0, marginBottom: el.variant === 'title' ? 2 : el.variant === 'label' ? 4 : 6 }}>
          <span
            style={{
              fontSize: el.variant === 'title' ? 16 : el.variant === 'label' ? 10 : 12,
              fontWeight: el.variant === 'title' ? 700 : el.variant === 'label' ? 600 : 400,
              textTransform: el.variant === 'label' ? 'uppercase' : undefined,
              letterSpacing: el.variant === 'label' ? '0.08em' : undefined,
              lineHeight: el.variant === 'body' ? '1.6' : undefined,
              color: el.variant === 'title' ? theme.textPrimary : el.variant === 'label' ? theme.textTertiary : theme.textSecondary,
            }}
          >
            {el.text}
          </span>
        </div>
      );

    /* ── Input ── */
    case 'input': {
      if (mode === 'preview' && onInputChange) {
        return (
          <PhoneInputInteractive
            el={el} theme={theme} skin={skin}
            inputValue={inputValue ?? ''}
            isFocused={!!isFocused}
            onInputChange={onInputChange}
            onFocus={onFocus!}
            onBlur={onBlur!}
          />
        );
      }
      return (
        <div style={{ marginLeft: mx, marginRight: mx, marginBottom: 10 }}>
          <div
            className="flex items-center"
            style={{
              height: el.variant === 'textarea' ? 64 : skin.inputHeight,
              paddingLeft: 10, paddingRight: 10,
              fontSize: 12,
              alignItems: el.variant === 'textarea' ? 'flex-start' : 'center',
              paddingTop: el.variant === 'textarea' ? 10 : 0,
              backgroundColor: skin.inputBorderStyle === 'bottom' ? 'transparent' : theme.surfaceBg,
              borderRadius: skin.inputRadius,
              color: theme.textMuted,
              ...(skin.inputBorderStyle === 'bottom'
                ? { borderBottomWidth: 1, borderColor: theme.surfaceBorder }
                : { borderWidth: 1, borderColor: theme.surfaceBorder }),
            }}
          >
            {el.text}
          </div>
        </div>
      );
    }

    /* ── Image Placeholder ── */
    case 'image-placeholder':
      return (
        <div style={{ marginLeft: mx, marginRight: mx, marginBottom: 10 }}>
          <div
            className="w-full flex items-center justify-center"
            style={{
              height: 140,
              backgroundColor: theme.surfaceBg,
              borderWidth: 1,
              borderColor: theme.surfaceBorder,
              borderRadius: skin.placeholderRadius,
            }}
          >
            <div className="flex flex-col items-center gap-1">
              <PhoneIcon name="image" color={theme.textMuted} size={24} strokeWidth={1.5} />
              <span style={{ fontSize: 10, color: theme.textMuted }}>{el.text}</span>
            </div>
          </div>
        </div>
      );

    /* ── Divider ── */
    case 'divider':
      return (
        <div style={{ marginLeft: mx + skin.dividerInset, marginRight: mx + skin.dividerInset, marginTop: 6, marginBottom: 6, borderTopWidth: 1, borderColor: theme.divider }} />
      );

    /* ── Bottom Navigation ── */
    case 'bottom-nav':
      return (
        <div
          className="mt-auto flex items-center justify-around shrink-0"
          style={{
            height: skin.navHeight,
            paddingLeft: 4, paddingRight: 4,
            backgroundColor: theme.navBg,
            borderTopWidth: skin.navTopBorder ? 1 : 0,
            borderColor: theme.navBorder,
          }}
        >
          {el.items?.map((item, i) => {
            // In preview mode, active state is driven by current screen label
            const isActive = mode === 'preview'
              ? currentScreenLabel.toLowerCase() === item.label.toLowerCase()
              : !!item.active;

            const handleNavClick = mode === 'preview' ? (e: React.MouseEvent) => {
              e.stopPropagation();
              // Explicit navigateTo takes priority over label matching
              if (item.navigateTo && allScreens.some(s => s.id === item.navigateTo)) {
                if (onNavigate) onNavigate(item.navigateTo);
                return;
              }
              const target = allScreens.find(s => s.label.toLowerCase() === item.label.toLowerCase());
              if (target && onNavigate) onNavigate(target.id);
            } : undefined;

            return (
              <div
                key={i}
                onClick={handleNavClick}
                className="flex flex-col items-center justify-center relative"
                style={{ flex: 1, height: '100%', gap: 2, cursor: mode === 'preview' ? 'pointer' : undefined }}
              >
                {/* Top bar indicator (Ant Design) */}
                {isActive && skin.navActiveIndicator === 'top-bar' && (
                  <div
                    className="absolute"
                    style={{ top: 0, left: '25%', right: '25%', height: 2, borderRadius: 1, backgroundColor: theme.accent }}
                  />
                )}

                {/* Icon */}
                <div
                  style={{
                    color: isActive ? theme.accent : theme.textMuted,
                    ...(isActive && skin.navActiveIndicator === 'glow'
                      ? { filter: `drop-shadow(0 0 4px ${theme.accent}60)` }
                      : {}),
                    transition: 'all 0.15s',
                  }}
                >
                  <PhoneIcon
                    name={item.icon}
                    color={isActive ? theme.accent : theme.textMuted}
                    size={skin.navIconSize}
                    strokeWidth={isActive ? 2 : 1.5}
                  />
                </div>

                {/* Label */}
                <span
                  style={{
                    fontSize: skin.navLabelSize,
                    fontWeight: isActive ? 600 : 400,
                    color: isActive ? theme.accent : theme.textMuted,
                  }}
                >
                  {item.label}
                </span>

                {/* Dot indicator (Expo) */}
                {isActive && skin.navActiveIndicator === 'dot' && (
                  <div
                    className="absolute"
                    style={{ bottom: 4, width: 4, height: 4, borderRadius: 9999, backgroundColor: theme.accent }}
                  />
                )}
              </div>
            );
          })}
        </div>
      );

    default:
      return null;
  }
}

/* ── Phone preview shell ── */

interface PhonePreviewProps {
  screen: Screen;
  allScreens: Screen[];
  theme: VisualTheme;
  skin: FrameworkSkin;
  mode: 'edit' | 'preview';
  selectedIndex: number | null;
  onElementClick: (index: number) => void;
  onDeselect: () => void;
  onReorder?: (fromIndex: number, toIndex: number) => void;
  onNavigate?: (screenId: string) => void;
  onBack?: () => void;
}

export const PhonePreview = React.memo(function PhonePreview({
  screen,
  allScreens,
  theme,
  skin,
  mode,
  selectedIndex,
  onElementClick,
  onDeselect,
  onReorder,
  onNavigate,
  onBack,
}: PhonePreviewProps) {
  const [dragIndex, setDragIndex] = useState<number | null>(null);
  const [dropTarget, setDropTarget] = useState<number | null>(null);
  const dragImageRef = useRef<HTMLDivElement>(null);

  const isEdit = mode === 'edit';
  const isPreview = mode === 'preview';

  // Ephemeral preview interaction state
  const interaction = usePreviewInteraction(allScreens);

  // Reset all preview state when mode changes
  useEffect(() => {
    interaction.reset();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mode]);

  // Compute hidden indices from search filter
  const hiddenIndices = isPreview
    ? interaction.getHiddenIndices(screen.id, screen.elements)
    : new Set<number>();

  const handleDragStart = useCallback((e: React.DragEvent, index: number) => {
    if (!isEdit) return;
    setDragIndex(index);
    e.dataTransfer.effectAllowed = 'move';
    e.dataTransfer.setData('text/plain', String(index));
    if (dragImageRef.current) {
      e.dataTransfer.setDragImage(dragImageRef.current, 0, 0);
    }
  }, [isEdit]);

  const handleDragOver = useCallback((e: React.DragEvent, index: number) => {
    if (!isEdit) return;
    e.preventDefault();
    e.dataTransfer.dropEffect = 'move';
    if (dragIndex !== null && index !== dragIndex) {
      setDropTarget(index);
    }
  }, [isEdit, dragIndex]);

  const handleDragLeave = useCallback(() => {
    setDropTarget(null);
  }, []);

  const handleDrop = useCallback((e: React.DragEvent, toIndex: number) => {
    if (!isEdit) return;
    e.preventDefault();
    const fromIndex = dragIndex;
    setDragIndex(null);
    setDropTarget(null);
    if (fromIndex !== null && fromIndex !== toIndex && onReorder) {
      onReorder(fromIndex, toIndex);
    }
  }, [isEdit, dragIndex, onReorder]);

  const handleDragEnd = useCallback(() => {
    setDragIndex(null);
    setDropTarget(null);
  }, []);

  return (
    <div className="flex-1 flex items-center justify-center bg-[#080b10] relative">
      <div ref={dragImageRef} style={{ position: 'fixed', top: -9999, left: -9999, width: 1, height: 1 }} />

      <div className="relative" onClick={onDeselect}>
        <div
          className="w-[300px] h-[620px] rounded-[36px] border-[3px] border-[#2a3140] shadow-2xl shadow-black/40 overflow-hidden flex flex-col"
          style={{ backgroundColor: theme.phoneBg }}
        >
          {/* Notch */}
          <div className="flex justify-center pt-1.5">
            <div className="w-24 h-5 rounded-full" style={{ backgroundColor: theme.notchBg }} />
          </div>

          {/* Screen content */}
          <div className="flex-1 flex flex-col overflow-y-auto pb-1" style={{ touchAction: 'manipulation', WebkitOverflowScrolling: 'touch' } as React.CSSProperties}>
            {screen.elements.map((el, i) => {
              // Hide elements filtered out by search
              if (hiddenIndices.has(i)) return null;

              const inputKey = `${screen.id}:${i}`;
              const searchKey = `search:${screen.id}:${i}`;

              return (
                <div
                  key={i}
                  draggable={isEdit}
                  onDragStart={isEdit ? (e) => handleDragStart(e, i) : undefined}
                  onDragOver={isEdit ? (e) => handleDragOver(e, i) : undefined}
                  onDragLeave={isEdit ? handleDragLeave : undefined}
                  onDrop={isEdit ? (e) => handleDrop(e, i) : undefined}
                  onDragEnd={isEdit ? handleDragEnd : undefined}
                  onClick={isEdit ? (e) => { e.stopPropagation(); onElementClick(i); } : undefined}
                  className={`relative transition-all ${
                    isEdit ? 'cursor-grab active:cursor-grabbing' : ''
                  } ${dragIndex === i ? 'opacity-30' : ''}`}
                  style={isEdit && selectedIndex === i ? { boxShadow: `inset 0 0 0 1px ${theme.accent}`, borderRadius: '0.5rem' } : undefined}
                >
                  {isEdit && dropTarget === i && dragIndex !== null && dragIndex !== i && (
                    <div
                      className="absolute left-3 right-3 h-[2px] rounded-full z-10"
                      style={{
                        backgroundColor: theme.accent,
                        top: dragIndex < i ? 'auto' : 0,
                        bottom: dragIndex < i ? 0 : 'auto',
                      }}
                    />
                  )}
                  <PhoneElementContent
                    el={el}
                    elIndex={i}
                    screenId={screen.id}
                    theme={theme}
                    skin={skin}
                    mode={mode}
                    allScreens={allScreens}
                    currentScreenLabel={screen.label}
                    onNavigate={onNavigate}
                    onBack={onBack}
                    // Input interaction props
                    inputValue={isPreview ? (interaction.inputValues[inputKey] ?? '') : undefined}
                    isFocused={isPreview ? interaction.focusedInput === inputKey : undefined}
                    onInputChange={isPreview ? (value: string) => interaction.setInputValue(inputKey, value) : undefined}
                    onFocus={isPreview ? () => interaction.setFocusedInput(inputKey) : undefined}
                    onBlur={isPreview ? () => interaction.setFocusedInput(null) : undefined}
                    // Search interaction props
                    searchValue={isPreview ? (interaction.searchQuery[screen.id] ?? '') : undefined}
                    isSearchFocused={isPreview ? interaction.focusedInput === searchKey : undefined}
                    onSearchChange={isPreview ? (value: string) => interaction.setSearchQuery(screen.id, value) : undefined}
                    onSearchFocus={isPreview ? () => interaction.setFocusedInput(searchKey) : undefined}
                    onSearchBlur={isPreview ? () => interaction.setFocusedInput(null) : undefined}
                    // Navigation resolution
                    onResolveNav={isPreview ? interaction.resolveNavTarget : undefined}
                  />
                </div>
              );
            })}
          </div>

          {/* Home indicator */}
          <div className="flex justify-center pb-2">
            <div className="w-28 h-1 rounded-full" style={{ backgroundColor: theme.textMuted }} />
          </div>
        </div>
      </div>
    </div>
  );
});
