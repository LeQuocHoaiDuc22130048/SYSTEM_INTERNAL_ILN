import type { CSSProperties, ComponentType, HTMLAttributes } from 'react';
import { motion } from 'motion/react';
import type { LucideIcon as BaseLucideIcon, LucideProps as BaseLucideProps } from 'lucide-react';
import {
  ArrowUpDown as Lucide_ArrowUpDown,
  Barcode as Lucide_Barcode,
  Building2 as Lucide_Building2,
  CalendarRange as Lucide_CalendarRange,
  Camera as Lucide_Camera,
  ChevronsLeft as Lucide_ChevronsLeft,
  ChevronsRight as Lucide_ChevronsRight,
  CloudOff as Lucide_CloudOff,
  Crop as Lucide_Crop,
  Dices as Lucide_Dices,
  FileCode as Lucide_FileCode,
  FilePlus2 as Lucide_FilePlus2,
  FileSpreadsheet as Lucide_FileSpreadsheet,
  FileText as Lucide_FileText,
  Filter as Lucide_Filter,
  Globe as Lucide_Globe,
  HardDrive as Lucide_HardDrive,
  Hash as Lucide_Hash,
  Image as Lucide_Image,
  ImageIcon as Lucide_ImageIcon,
  ImagePlus as Lucide_ImagePlus,
  Inbox as Lucide_Inbox,
  Landmark as Lucide_Landmark,
  Layout as Lucide_Layout,
  Lightbulb as Lucide_Lightbulb,
  List as Lucide_List,
  MinusCircle as Lucide_MinusCircle,
  Move as Lucide_Move,
  Power as Lucide_Power,
  Printer as Lucide_Printer,
  QrCode as Lucide_QrCode,
  Share2 as Lucide_Share2,
  Smartphone as Lucide_Smartphone,
  Star as Lucide_Star,
  Tablet as Lucide_Tablet,
  Tag as Lucide_Tag,
  Type as Lucide_Type,
  WifiOff as Lucide_WifiOff,
  XCircle as Lucide_XCircle,
  ZoomIn as Lucide_ZoomIn,
  ZoomOut as Lucide_ZoomOut,
} from 'lucide-react';

import { AArrowUpIcon } from '../ui/a-arrow-up';
import { ActivityIcon } from '../ui/activity';
import { ArrowDownIcon } from '../ui/arrow-down';
import { ArrowDownLeftIcon } from '../ui/arrow-down-left';
import { ArrowLeftIcon } from '../ui/arrow-left';
import { ArrowRightIcon } from '../ui/arrow-right';
import { ArrowUpIcon } from '../ui/arrow-up';
import { ArrowUpRightIcon } from '../ui/arrow-up-right';
import { AttachFileIcon } from '../ui/attach-file';
import { BadgeAlertIcon } from '../ui/badge-alert';
import { BellIcon } from '../ui/bell';
import { BoxIcon } from '../ui/box';
import { BoxesIcon } from '../ui/boxes';
import { BriefcaseBusinessIcon } from '../ui/briefcase-business';
import { CalendarCheckIcon } from '../ui/calendar-check';
import { CalendarCogIcon } from '../ui/calendar-cog';
import { CalendarDaysIcon } from '../ui/calendar-days';
import { CartIcon } from '../ui/cart';
import { ChartColumnIncreasingIcon } from '../ui/chart-column-increasing';
import { ChartPieIcon } from '../ui/chart-pie';
import { CheckIcon } from '../ui/check';
import { CheckCheckIcon } from '../ui/check-check';
import { ChevronDownIcon } from '../ui/chevron-down';
import { ChevronLeftIcon } from '../ui/chevron-left';
import { ChevronRightIcon } from '../ui/chevron-right';
import { ChevronUpIcon } from '../ui/chevron-up';
import { CircleCheckIcon } from '../ui/circle-check';
import { CircleHelpIcon } from '../ui/circle-help';
import { ClipboardCheckIcon } from '../ui/clipboard-check';
import { ClockIcon } from '../ui/clock';
import { CloudUploadIcon } from '../ui/cloud-upload';
import { CompassIcon } from '../ui/compass';
import { CopyIcon } from '../ui/copy';
import { CpuIcon } from '../ui/cpu';
import { CreditCardIcon } from '../ui/credit-card';
import { DatabaseBackupIcon } from '../ui/database-backup';
import { DeleteIcon } from '../ui/delete';
import { DownloadIcon } from '../ui/download';
import { ExternalLinkIcon } from '../ui/external-link';
import { EyeIcon } from '../ui/eye';
import { EyeOffIcon } from '../ui/eye-off';
import { FileCheck2Icon } from '../ui/file-check-2';
import { FingerprintIcon } from '../ui/fingerprint';
import { FlameIcon } from '../ui/flame';
import { FolderArchiveIcon } from '../ui/folder-archive';
import { GripVerticalIcon } from '../ui/grip-vertical';
import { HistoryIcon } from '../ui/history';
import { KeyIcon } from '../ui/key';
import { LayersIcon } from '../ui/layers';
import { LayoutGridIcon } from '../ui/layout-grid';
import { LayoutPanelTopIcon } from '../ui/layout-panel-top';
import { Link2Icon } from '../ui/link-2';
import { LoaderCircleIcon } from '../ui/loader-circle';
import { LocateIcon } from '../ui/locate';
import { LockIcon } from '../ui/lock';
import { LockOpenIcon } from '../ui/lock-open';
import { LogInIcon } from '../ui/login';
import { LogoutIcon } from '../ui/logout';
import { MailCheckIcon } from '../ui/mail-check';
import { MapPinIcon } from '../ui/map-pin';
import { Maximize2Icon } from '../ui/maximize-2';
import { MenuIcon } from '../ui/menu';
import { MessageSquareIcon } from '../ui/message-square';
import { MessageSquareCheckIcon } from '../ui/message-square-check';
import { MessageSquarePlusIcon } from '../ui/message-square-plus';
import { MinimizeIcon } from '../ui/minimize';
import { MoonIcon } from '../ui/moon';
import { PaletteIcon } from '../ui/palette';
import { PanelLeftCloseIcon } from '../ui/panel-left-close';
import { PanelLeftOpenIcon } from '../ui/panel-left-open';
import { PauseIcon } from '../ui/pause';
import { PhoneIcon } from '../ui/phone';
import { PhoneCallIcon } from '../ui/phone-call';
import { PlayIcon } from '../ui/play';
import { PlusIcon } from '../ui/plus';
import { RefreshCWIcon } from '../ui/refresh-cw';
import { RocketIcon } from '../ui/rocket';
import { RotateCCWIcon } from '../ui/rotate-ccw';
import { RotateCWIcon } from '../ui/rotate-cw';
import { SearchIcon } from '../ui/search';
import { SendIcon } from '../ui/send';
import { ServerIcon } from '../ui/server';
import { SettingsIcon } from '../ui/settings';
import { ShieldCheckIcon } from '../ui/shield-check';
import { SlidersHorizontalIcon } from '../ui/sliders-horizontal';
import { SparklesIcon } from '../ui/sparkles';
import { SquarePenIcon } from '../ui/square-pen';
import { SunIcon } from '../ui/sun';
import { TerminalIcon } from '../ui/terminal';
import { UploadIcon } from '../ui/upload';
import { UserIcon } from '../ui/user';
import { UserCheckIcon } from '../ui/user-check';
import { UserPlusIcon } from '../ui/user-plus';
import { UserRoundCogIcon } from '../ui/user-round-cog';
import { UsersIcon } from '../ui/users';
import { WifiIcon } from '../ui/wifi';
import { WrenchIcon } from '../ui/wrench';
import { XIcon } from '../ui/x';
import { ZapIcon } from '../ui/zap';

export interface AnimatedIconProps extends Omit<HTMLAttributes<HTMLSpanElement>, 'color'> {
  size?: number | string;
  color?: string;
  strokeWidth?: number | string;
  absoluteStrokeWidth?: boolean;
  fill?: string;
}

export type LucideProps = AnimatedIconProps;
export type LucideIcon = ComponentType<AnimatedIconProps>;

type RawAnimatedIcon = ComponentType<{ size?: number; className?: string; style?: CSSProperties } & HTMLAttributes<HTMLDivElement>>;

function adaptAnimatedIcon(IconComponent: RawAnimatedIcon, displayName: string): LucideIcon {
  const Adapted: LucideIcon = ({
    size = 24,
    color,
    strokeWidth: _strokeWidth,
    absoluteStrokeWidth: _absoluteStrokeWidth,
    fill: _fill,
    className,
    style,
    ...rest
  }) => {
    const numericSize = typeof size === 'number' ? size : Number.parseInt(String(size), 10) || 24;
    return (
      <IconComponent
        size={numericSize}
        className={className}
        style={{
          display: 'inline-flex',
          alignItems: 'center',
          justifyContent: 'center',
          lineHeight: 0,
          flexShrink: 0,
          ...(color ? { color } : null),
          ...style,
        }}
        {...(rest as HTMLAttributes<HTMLDivElement>)}
      />
    );
  };
  Adapted.displayName = displayName;
  return Adapted;
}

function adaptFallbackLucide(IconComponent: BaseLucideIcon, displayName: string): LucideIcon {
  const Adapted: LucideIcon = ({
    size = 24,
    color,
    strokeWidth,
    absoluteStrokeWidth,
    fill,
    className,
    style,
    ...rest
  }) => {
    const svgProps: BaseLucideProps = { size };
    if (color !== undefined) svgProps.color = color;
    if (strokeWidth !== undefined) svgProps.strokeWidth = strokeWidth;
    if (absoluteStrokeWidth !== undefined) svgProps.absoluteStrokeWidth = absoluteStrokeWidth;
    if (fill !== undefined) svgProps.fill = fill;
    return (
      <motion.span
        className={className}
        whileHover={{ scale: 1.12, rotate: -4 }}
        whileTap={{ scale: 0.92 }}
        transition={{ type: 'spring', stiffness: 420, damping: 20 }}
        style={{
          display: 'inline-flex',
          alignItems: 'center',
          justifyContent: 'center',
          lineHeight: 0,
          flexShrink: 0,
          ...(color ? { color } : null),
          ...style,
        }}
        {...(rest as Record<string, unknown>)}
      >
        <IconComponent {...svgProps} />
      </motion.span>
    );
  };
  Adapted.displayName = displayName;
  return Adapted;
}

// Official @lucide-animated icons (102 installed components)
export const AArrowUp: LucideIcon = adaptAnimatedIcon(AArrowUpIcon, 'AArrowUp');
export const Activity: LucideIcon = adaptAnimatedIcon(ActivityIcon, 'Activity');
export const AlertCircle: LucideIcon = adaptAnimatedIcon(BadgeAlertIcon, 'AlertCircle');
export const AlertTriangle: LucideIcon = adaptAnimatedIcon(BadgeAlertIcon, 'AlertTriangle');
export const ArrowDown: LucideIcon = adaptAnimatedIcon(ArrowDownIcon, 'ArrowDown');
export const ArrowDownLeft: LucideIcon = adaptAnimatedIcon(ArrowDownLeftIcon, 'ArrowDownLeft');
export const ArrowLeft: LucideIcon = adaptAnimatedIcon(ArrowLeftIcon, 'ArrowLeft');
export const ArrowRight: LucideIcon = adaptAnimatedIcon(ArrowRightIcon, 'ArrowRight');
export const ArrowUp: LucideIcon = adaptAnimatedIcon(ArrowUpIcon, 'ArrowUp');
export const ArrowUpRight: LucideIcon = adaptAnimatedIcon(ArrowUpRightIcon, 'ArrowUpRight');
export const BarChart3: LucideIcon = adaptAnimatedIcon(ChartColumnIncreasingIcon, 'BarChart3');
export const Bell: LucideIcon = adaptAnimatedIcon(BellIcon, 'Bell');
export const Boxes: LucideIcon = adaptAnimatedIcon(BoxesIcon, 'Boxes');
export const Briefcase: LucideIcon = adaptAnimatedIcon(BriefcaseBusinessIcon, 'Briefcase');
export const Calendar: LucideIcon = adaptAnimatedIcon(CalendarDaysIcon, 'Calendar');
export const CalendarCheck: LucideIcon = adaptAnimatedIcon(CalendarCheckIcon, 'CalendarCheck');
export const CalendarCog: LucideIcon = adaptAnimatedIcon(CalendarCogIcon, 'CalendarCog');
export const CalendarDays: LucideIcon = adaptAnimatedIcon(CalendarDaysIcon, 'CalendarDays');
export const Check: LucideIcon = adaptAnimatedIcon(CheckIcon, 'Check');
export const CheckCheck: LucideIcon = adaptAnimatedIcon(CheckCheckIcon, 'CheckCheck');
export const CheckCircle: LucideIcon = adaptAnimatedIcon(CircleCheckIcon, 'CheckCircle');
export const CheckCircle2: LucideIcon = adaptAnimatedIcon(CircleCheckIcon, 'CheckCircle2');
export const ChevronDown: LucideIcon = adaptAnimatedIcon(ChevronDownIcon, 'ChevronDown');
export const ChevronLeft: LucideIcon = adaptAnimatedIcon(ChevronLeftIcon, 'ChevronLeft');
export const ChevronRight: LucideIcon = adaptAnimatedIcon(ChevronRightIcon, 'ChevronRight');
export const ChevronUp: LucideIcon = adaptAnimatedIcon(ChevronUpIcon, 'ChevronUp');
export const ClipboardCheck: LucideIcon = adaptAnimatedIcon(ClipboardCheckIcon, 'ClipboardCheck');
export const ClipboardList: LucideIcon = adaptAnimatedIcon(ClipboardCheckIcon, 'ClipboardList');
export const Clock: LucideIcon = adaptAnimatedIcon(ClockIcon, 'Clock');
export const Copy: LucideIcon = adaptAnimatedIcon(CopyIcon, 'Copy');
export const Cpu: LucideIcon = adaptAnimatedIcon(CpuIcon, 'Cpu');
export const CreditCard: LucideIcon = adaptAnimatedIcon(CreditCardIcon, 'CreditCard');
export const Database: LucideIcon = adaptAnimatedIcon(DatabaseBackupIcon, 'Database');
export const Download: LucideIcon = adaptAnimatedIcon(DownloadIcon, 'Download');
export const Edit: LucideIcon = adaptAnimatedIcon(SquarePenIcon, 'Edit');
export const Edit2: LucideIcon = adaptAnimatedIcon(SquarePenIcon, 'Edit2');
export const Edit3: LucideIcon = adaptAnimatedIcon(SquarePenIcon, 'Edit3');
export const ExternalLink: LucideIcon = adaptAnimatedIcon(ExternalLinkIcon, 'ExternalLink');
export const Eye: LucideIcon = adaptAnimatedIcon(EyeIcon, 'Eye');
export const EyeOff: LucideIcon = adaptAnimatedIcon(EyeOffIcon, 'EyeOff');
export const FileArchive: LucideIcon = adaptAnimatedIcon(FolderArchiveIcon, 'FileArchive');
export const FileCheck2: LucideIcon = adaptAnimatedIcon(FileCheck2Icon, 'FileCheck2');
export const Fingerprint: LucideIcon = adaptAnimatedIcon(FingerprintIcon, 'Fingerprint');
export const Flame: LucideIcon = adaptAnimatedIcon(FlameIcon, 'Flame');
export const History: LucideIcon = adaptAnimatedIcon(HistoryIcon, 'History');
export const Info: LucideIcon = adaptAnimatedIcon(CircleHelpIcon, 'Info');
export const Key: LucideIcon = adaptAnimatedIcon(KeyIcon, 'Key');
export const KeyRound: LucideIcon = adaptAnimatedIcon(KeyIcon, 'KeyRound');
export const Layers: LucideIcon = adaptAnimatedIcon(LayersIcon, 'Layers');
export const LayoutDashboard: LucideIcon = adaptAnimatedIcon(LayoutPanelTopIcon, 'LayoutDashboard');
export const LayoutGrid: LucideIcon = adaptAnimatedIcon(LayoutGridIcon, 'LayoutGrid');
export const Link2: LucideIcon = adaptAnimatedIcon(Link2Icon, 'Link2');
export const Loader2: LucideIcon = adaptAnimatedIcon(LoaderCircleIcon, 'Loader2');
export const LocateFixed: LucideIcon = adaptAnimatedIcon(LocateIcon, 'LocateFixed');
export const Lock: LucideIcon = adaptAnimatedIcon(LockIcon, 'Lock');
export const LogIn: LucideIcon = adaptAnimatedIcon(LogInIcon, 'LogIn');
export const LogOut: LucideIcon = adaptAnimatedIcon(LogoutIcon, 'LogOut');
export const Mail: LucideIcon = adaptAnimatedIcon(MailCheckIcon, 'Mail');
export const MapPin: LucideIcon = adaptAnimatedIcon(MapPinIcon, 'MapPin');
export const Maximize2: LucideIcon = adaptAnimatedIcon(Maximize2Icon, 'Maximize2');
export const Menu: LucideIcon = adaptAnimatedIcon(MenuIcon, 'Menu');
export const MessageSquare: LucideIcon = adaptAnimatedIcon(MessageSquareIcon, 'MessageSquare');
export const MessageSquareCheck: LucideIcon = adaptAnimatedIcon(MessageSquareCheckIcon, 'MessageSquareCheck');
export const MessageSquarePlus: LucideIcon = adaptAnimatedIcon(MessageSquarePlusIcon, 'MessageSquarePlus');
export const Minimize2: LucideIcon = adaptAnimatedIcon(MinimizeIcon, 'Minimize2');
export const Moon: LucideIcon = adaptAnimatedIcon(MoonIcon, 'Moon');
export const MoreVertical: LucideIcon = adaptAnimatedIcon(GripVerticalIcon, 'MoreVertical');
export const Navigation: LucideIcon = adaptAnimatedIcon(CompassIcon, 'Navigation');
export const Package: LucideIcon = adaptAnimatedIcon(BoxIcon, 'Package');
export const PackageCheck: LucideIcon = adaptAnimatedIcon(BoxIcon, 'PackageCheck');
export const Palette: LucideIcon = adaptAnimatedIcon(PaletteIcon, 'Palette');
export const PanelLeftClose: LucideIcon = adaptAnimatedIcon(PanelLeftCloseIcon, 'PanelLeftClose');
export const PanelLeftOpen: LucideIcon = adaptAnimatedIcon(PanelLeftOpenIcon, 'PanelLeftOpen');
export const Paperclip: LucideIcon = adaptAnimatedIcon(AttachFileIcon, 'Paperclip');
export const Pause: LucideIcon = adaptAnimatedIcon(PauseIcon, 'Pause');
export const Phone: LucideIcon = adaptAnimatedIcon(PhoneIcon, 'Phone');
export const PhoneCall: LucideIcon = adaptAnimatedIcon(PhoneCallIcon, 'PhoneCall');
export const PieChart: LucideIcon = adaptAnimatedIcon(ChartPieIcon, 'PieChart');
export const Play: LucideIcon = adaptAnimatedIcon(PlayIcon, 'Play');
export const Plus: LucideIcon = adaptAnimatedIcon(PlusIcon, 'Plus');
export const RefreshCw: LucideIcon = adaptAnimatedIcon(RefreshCWIcon, 'RefreshCw');
export const Rocket: LucideIcon = adaptAnimatedIcon(RocketIcon, 'Rocket');
export const RotateCcw: LucideIcon = adaptAnimatedIcon(RotateCCWIcon, 'RotateCcw');
export const RotateCw: LucideIcon = adaptAnimatedIcon(RotateCWIcon, 'RotateCw');
export const Save: LucideIcon = adaptAnimatedIcon(CheckIcon, 'Save');
export const Search: LucideIcon = adaptAnimatedIcon(SearchIcon, 'Search');
export const Send: LucideIcon = adaptAnimatedIcon(SendIcon, 'Send');
export const Server: LucideIcon = adaptAnimatedIcon(ServerIcon, 'Server');
export const Settings: LucideIcon = adaptAnimatedIcon(SettingsIcon, 'Settings');
export const Settings2: LucideIcon = adaptAnimatedIcon(SettingsIcon, 'Settings2');
export const Shield: LucideIcon = adaptAnimatedIcon(ShieldCheckIcon, 'Shield');
export const ShieldAlert: LucideIcon = adaptAnimatedIcon(BadgeAlertIcon, 'ShieldAlert');
export const ShieldCheck: LucideIcon = adaptAnimatedIcon(ShieldCheckIcon, 'ShieldCheck');
export const ShoppingCart: LucideIcon = adaptAnimatedIcon(CartIcon, 'ShoppingCart');
export const Sliders: LucideIcon = adaptAnimatedIcon(SlidersHorizontalIcon, 'Sliders');
export const SlidersHorizontal: LucideIcon = adaptAnimatedIcon(SlidersHorizontalIcon, 'SlidersHorizontal');
export const Sparkles: LucideIcon = adaptAnimatedIcon(SparklesIcon, 'Sparkles');
export const Sun: LucideIcon = adaptAnimatedIcon(SunIcon, 'Sun');
export const Terminal: LucideIcon = adaptAnimatedIcon(TerminalIcon, 'Terminal');
export const Trash2: LucideIcon = adaptAnimatedIcon(DeleteIcon, 'Trash2');
export const Unlock: LucideIcon = adaptAnimatedIcon(LockOpenIcon, 'Unlock');
export const Upload: LucideIcon = adaptAnimatedIcon(UploadIcon, 'Upload');
export const UploadCloud: LucideIcon = adaptAnimatedIcon(CloudUploadIcon, 'UploadCloud');
export const User: LucideIcon = adaptAnimatedIcon(UserIcon, 'User');
export const UserCheck: LucideIcon = adaptAnimatedIcon(UserCheckIcon, 'UserCheck');
export const UserCog: LucideIcon = adaptAnimatedIcon(UserRoundCogIcon, 'UserCog');
export const UserPlus: LucideIcon = adaptAnimatedIcon(UserPlusIcon, 'UserPlus');
export const Users: LucideIcon = adaptAnimatedIcon(UsersIcon, 'Users');
export const Wifi: LucideIcon = adaptAnimatedIcon(WifiIcon, 'Wifi');
export const Wrench: LucideIcon = adaptAnimatedIcon(WrenchIcon, 'Wrench');
export const X: LucideIcon = adaptAnimatedIcon(XIcon, 'X');
export const Zap: LucideIcon = adaptAnimatedIcon(ZapIcon, 'Zap');

// Remaining icons not yet in @lucide-animated registry (motion-animated fallback)
export const ArrowUpDown: LucideIcon = adaptFallbackLucide(Lucide_ArrowUpDown, 'ArrowUpDown');
export const Barcode: LucideIcon = adaptFallbackLucide(Lucide_Barcode, 'Barcode');
export const Building2: LucideIcon = adaptFallbackLucide(Lucide_Building2, 'Building2');
export const CalendarRange: LucideIcon = adaptFallbackLucide(Lucide_CalendarRange, 'CalendarRange');
export const Camera: LucideIcon = adaptFallbackLucide(Lucide_Camera, 'Camera');
export const ChevronsLeft: LucideIcon = adaptFallbackLucide(Lucide_ChevronsLeft, 'ChevronsLeft');
export const ChevronsRight: LucideIcon = adaptFallbackLucide(Lucide_ChevronsRight, 'ChevronsRight');
export const CloudOff: LucideIcon = adaptFallbackLucide(Lucide_CloudOff, 'CloudOff');
export const Crop: LucideIcon = adaptFallbackLucide(Lucide_Crop, 'Crop');
export const Dices: LucideIcon = adaptFallbackLucide(Lucide_Dices, 'Dices');
export const FileCode: LucideIcon = adaptFallbackLucide(Lucide_FileCode, 'FileCode');
export const FilePlus2: LucideIcon = adaptFallbackLucide(Lucide_FilePlus2, 'FilePlus2');
export const FileSpreadsheet: LucideIcon = adaptFallbackLucide(Lucide_FileSpreadsheet, 'FileSpreadsheet');
export const FileText: LucideIcon = adaptFallbackLucide(Lucide_FileText, 'FileText');
export const Filter: LucideIcon = adaptFallbackLucide(Lucide_Filter, 'Filter');
export const Globe: LucideIcon = adaptFallbackLucide(Lucide_Globe, 'Globe');
export const HardDrive: LucideIcon = adaptFallbackLucide(Lucide_HardDrive, 'HardDrive');
export const Hash: LucideIcon = adaptFallbackLucide(Lucide_Hash, 'Hash');
export const Image: LucideIcon = adaptFallbackLucide(Lucide_Image, 'Image');
export const ImageIcon: LucideIcon = adaptFallbackLucide(Lucide_ImageIcon, 'ImageIcon');
export const ImagePlus: LucideIcon = adaptFallbackLucide(Lucide_ImagePlus, 'ImagePlus');
export const Inbox: LucideIcon = adaptFallbackLucide(Lucide_Inbox, 'Inbox');
export const Landmark: LucideIcon = adaptFallbackLucide(Lucide_Landmark, 'Landmark');
export const Layout: LucideIcon = adaptFallbackLucide(Lucide_Layout, 'Layout');
export const Lightbulb: LucideIcon = adaptFallbackLucide(Lucide_Lightbulb, 'Lightbulb');
export const List: LucideIcon = adaptFallbackLucide(Lucide_List, 'List');
export const MinusCircle: LucideIcon = adaptFallbackLucide(Lucide_MinusCircle, 'MinusCircle');
export const Move: LucideIcon = adaptFallbackLucide(Lucide_Move, 'Move');
export const Power: LucideIcon = adaptFallbackLucide(Lucide_Power, 'Power');
export const Printer: LucideIcon = adaptFallbackLucide(Lucide_Printer, 'Printer');
export const QrCode: LucideIcon = adaptFallbackLucide(Lucide_QrCode, 'QrCode');
export const Share2: LucideIcon = adaptFallbackLucide(Lucide_Share2, 'Share2');
export const Smartphone: LucideIcon = adaptFallbackLucide(Lucide_Smartphone, 'Smartphone');
export const Star: LucideIcon = adaptFallbackLucide(Lucide_Star, 'Star');
export const Tablet: LucideIcon = adaptFallbackLucide(Lucide_Tablet, 'Tablet');
export const Tag: LucideIcon = adaptFallbackLucide(Lucide_Tag, 'Tag');
export const Type: LucideIcon = adaptFallbackLucide(Lucide_Type, 'Type');
export const WifiOff: LucideIcon = adaptFallbackLucide(Lucide_WifiOff, 'WifiOff');
export const XCircle: LucideIcon = adaptFallbackLucide(Lucide_XCircle, 'XCircle');
export const ZoomIn: LucideIcon = adaptFallbackLucide(Lucide_ZoomIn, 'ZoomIn');
export const ZoomOut: LucideIcon = adaptFallbackLucide(Lucide_ZoomOut, 'ZoomOut');
