'use client';

import React from 'react';
import {
  // Navigation
  Home, Search, Heart, ShoppingCart, User, Compass, PlusCircle,
  Bell, Star, Calendar, Package, Menu, BarChart3, BookOpen,
  ArrowLeftRight, ArrowDown, Rss, LayoutGrid, HandMetal,
  // Media & Communication
  Camera, Folder, MessageCircle, Phone, Users, Headphones, Music,
  Music2, ListMusic, Play, Volume2, Image,
  // Business & Finance
  CreditCard, Building2, DollarSign, Banknote, Briefcase, Receipt,
  TrendingUp, Store,
  // Settings & System
  Settings, Lock, Key, Shield, Eye, Ban, Info, HelpCircle,
  AlertTriangle, Zap, Wifi, Type, SlidersHorizontal,
  // Files & Content
  FileText, ClipboardList, PenLine, Pencil, Paperclip, Newspaper,
  Tag, Link, Download, Mail, Megaphone, Gift,
  // Transport & Location
  MapPin, Plane, Car, Truck, Globe, Bike,
  // Nature & Weather
  Sun, Cloud, CloudSun, CloudRain, Wind, Droplet, Snowflake,
  Leaf, Flame, Moon, TreePalm, TreeDeciduous,
  // Health & Fitness
  Dumbbell, HeartPulse, Trophy, Medal,
  // Tech
  Laptop, Smartphone, Plug, Watch, Tv, HardDrive, Microscope,
  Radio, Wrench,
  // Shapes & UI
  CircleDot, Circle, Check, X, ChevronRight, ArrowLeft, ArrowRight,
  ChevronLeft, MoreHorizontal, MoreVertical, LogOut, Hash,
  // Food
  Utensils, Coffee, Pizza,
  // Education
  GraduationCap, BookUser,
  // Other
  Palette, Clapperboard, Clock, Ruler, Library, Hospital,
  Contact,
} from 'lucide-react';

type LucideIcon = React.ComponentType<{
  size?: number | string;
  color?: string;
  strokeWidth?: number | string;
}>;

/** Curated map of icon name → Lucide component for the phone preview mockup. */
const ICON_MAP: Record<string, LucideIcon> = {
  // ── Navigation ──
  'home': Home,
  'search': Search,
  'heart': Heart,
  'shopping-cart': ShoppingCart,
  'user': User,
  'compass': Compass,
  'plus-circle': PlusCircle,
  'bell': Bell,
  'star': Star,
  'calendar': Calendar,
  'package': Package,
  'menu': Menu,
  'bar-chart': BarChart3,
  'book-open': BookOpen,
  'arrow-left-right': ArrowLeftRight,
  'arrow-down': ArrowDown,
  'rss': Rss,
  'layout-grid': LayoutGrid,
  'hand-metal': HandMetal,

  // ── Media & Communication ──
  'camera': Camera,
  'folder': Folder,
  'message-circle': MessageCircle,
  'phone': Phone,
  'users': Users,
  'headphones': Headphones,
  'music': Music,
  'music-2': Music2,
  'list-music': ListMusic,
  'play': Play,
  'volume-2': Volume2,
  'image': Image,

  // ── Business & Finance ──
  'credit-card': CreditCard,
  'building': Building2,
  'dollar-sign': DollarSign,
  'banknote': Banknote,
  'briefcase': Briefcase,
  'receipt': Receipt,
  'trending-up': TrendingUp,
  'store': Store,

  // ── Settings & System ──
  'settings': Settings,
  'lock': Lock,
  'key': Key,
  'shield': Shield,
  'eye': Eye,
  'ban': Ban,
  'info': Info,
  'help-circle': HelpCircle,
  'alert-triangle': AlertTriangle,
  'zap': Zap,
  'wifi': Wifi,
  'type': Type,
  'sliders': SlidersHorizontal,

  // ── Files & Content ──
  'file-text': FileText,
  'clipboard-list': ClipboardList,
  'pen-line': PenLine,
  'pencil': Pencil,
  'paperclip': Paperclip,
  'newspaper': Newspaper,
  'tag': Tag,
  'link': Link,
  'download': Download,
  'mail': Mail,
  'megaphone': Megaphone,
  'gift': Gift,

  // ── Transport & Location ──
  'map-pin': MapPin,
  'plane': Plane,
  'car': Car,
  'truck': Truck,
  'globe': Globe,
  'bike': Bike,

  // ── Nature & Weather ──
  'sun': Sun,
  'cloud': Cloud,
  'cloud-sun': CloudSun,
  'cloud-rain': CloudRain,
  'wind': Wind,
  'droplet': Droplet,
  'snowflake': Snowflake,
  'leaf': Leaf,
  'flame': Flame,
  'moon': Moon,
  'tree-palm': TreePalm,
  'tree': TreeDeciduous,

  // ── Health & Fitness ──
  'dumbbell': Dumbbell,
  'heart-pulse': HeartPulse,
  'trophy': Trophy,
  'medal': Medal,

  // ── Tech ──
  'laptop': Laptop,
  'smartphone': Smartphone,
  'plug': Plug,
  'watch': Watch,
  'tv': Tv,
  'hard-drive': HardDrive,
  'microscope': Microscope,
  'radio': Radio,
  'wrench': Wrench,

  // ── Shapes & UI ──
  'circle-dot': CircleDot,
  'circle': Circle,
  'check': Check,
  'x': X,
  'chevron-right': ChevronRight,
  'arrow-left': ArrowLeft,
  'arrow-right': ArrowRight,
  'chevron-left': ChevronLeft,
  'more-horizontal': MoreHorizontal,
  'more-vertical': MoreVertical,
  'log-out': LogOut,
  'hash': Hash,

  // ── Food ──
  'utensils': Utensils,
  'coffee': Coffee,
  'pizza': Pizza,

  // ── Education ──
  'graduation-cap': GraduationCap,
  'book-user': BookUser,

  // ── Other ──
  'palette': Palette,
  'clapperboard': Clapperboard,
  'clock': Clock,
  'ruler': Ruler,
  'library': Library,
  'hospital': Hospital,
  'contact': Contact,
};

/**
 * Renders a Lucide icon by name, optimized for the phone preview mockup.
 * Falls back to rendering raw text if no matching icon is found.
 */
export function PhoneIcon({
  name,
  color,
  size = 16,
  strokeWidth = 1.75,
}: {
  name: string;
  color: string;
  size?: number;
  strokeWidth?: number;
}) {
  const IconComponent = ICON_MAP[name];
  if (!IconComponent) {
    // Fallback: render as text for numbers, letters, or unknown icons
    return (
      <span
        style={{
          fontSize: Math.round(size * 0.8),
          lineHeight: 1,
          color,
          fontWeight: 600,
          display: 'inline-flex',
          alignItems: 'center',
          justifyContent: 'center',
          width: size,
          height: size,
        }}
      >
        {name}
      </span>
    );
  }

  return <IconComponent size={size} color={color} strokeWidth={strokeWidth} />;
}
