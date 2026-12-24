import { getAuthHeaders, getJsonAuthHeaders } from './auth';

export interface PortalSupportConfig {
  hotlineNumber: string;
  hotlineLabel: string;
  zaloUrl: string;
  zaloLabel: string;
  workingHours: string;
  workshopAddress: string;
  mapUrl?: string;
  latitude?: number;
  longitude?: number;
  mapImageUrl?: string;
  bankName?: string;
  bankBin?: string;
  bankAccountNumber?: string;
  bankAccountHolder?: string;
  warrantyPolicy?: string;
  aboutSectionTitle?: string;
  aboutCardTitle?: string;
  aboutSheetTitle?: string;
  aboutDescription?: string;
  aboutHighlights?: string[];
  aboutImageUrl?: string;
  aboutWorkshopName?: string;
  aboutWebsiteUrl?: string;
  aboutEmail?: string;
  aboutVisible?: boolean;
  updatedAt?: string;
}

export interface UpdateAboutUsRequest {
  aboutSectionTitle?: string;
  aboutCardTitle?: string;
  aboutSheetTitle?: string;
  aboutDescription?: string;
  aboutHighlights?: string[];
  aboutImageUrl?: string;
  clearImage?: boolean;
  aboutWorkshopName?: string;
  aboutWebsiteUrl?: string;
  aboutEmail?: string;
  aboutVisible?: boolean;
  workshopAddress?: string;
  workingHours?: string;
}

export interface UpdatePortalSupportConfigRequest {
  hotlineNumber: string;
  hotlineLabel?: string;
  zaloUrl: string;
  zaloLabel?: string;
  workingHours?: string;
  workshopAddress?: string;
  mapUrl?: string;
  latitude?: number;
  longitude?: number;
  mapImageUrl?: string;
  bankName?: string;
  bankBin?: string;
  bankAccountNumber?: string;
  bankAccountHolder?: string;
}

const API_BASE = '/api/v1';

export async function getPortalSupportConfig(): Promise<PortalSupportConfig> {
  const res = await fetch(`${API_BASE}/portal/support-info`, {
    headers: getAuthHeaders(),
  });
  if (!res.ok) {
    throw new Error('Không thể tải cấu hình kênh hỗ trợ');
  }
  const json = await res.json();
  return json.data;
}

export async function updatePortalSupportConfig(
  req: UpdatePortalSupportConfigRequest
): Promise<PortalSupportConfig> {
  const res = await fetch(`${API_BASE}/admin/portal-config`, {
    method: 'PUT',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(req),
  });
  if (!res.ok) {
    const errorJson = await res.json().catch(() => ({}));
    throw new Error(errorJson.message || 'Không thể cập nhật cấu hình kênh hỗ trợ');
  }
  const json = await res.json();
  return json.data;
}

export async function getAboutUsConfig(): Promise<PortalSupportConfig> {
  const res = await fetch(`${API_BASE}/admin/portal-config/about`, {
    headers: getAuthHeaders(),
  });
  if (res.ok) {
    const json = await res.json();
    return json.data;
  }
  const pubRes = await fetch(`${API_BASE}/portal/support-info`, {
    headers: getAuthHeaders(),
  });
  if (!pubRes.ok) {
    throw new Error('Không thể tải thông tin Giới thiệu về chúng tôi');
  }
  const pubJson = await pubRes.json();
  return pubJson.data;
}

export async function updateAboutUsConfig(
  req: UpdateAboutUsRequest,
  imageFile?: File | null
): Promise<PortalSupportConfig> {
  let res: Response;
  if (imageFile) {
    const fd = new FormData();
    fd.append('data', new Blob([JSON.stringify(req)], { type: 'application/json' }));
    fd.append('image', imageFile);
    res = await fetch(`${API_BASE}/admin/portal-config/about`, {
      method: 'PUT',
      headers: getAuthHeaders(),
      body: fd,
    });
  } else {
    res = await fetch(`${API_BASE}/admin/portal-config/about`, {
      method: 'PUT',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
  }
  if (!res.ok) {
    const errorJson = await res.json().catch(() => ({}));
    throw new Error(errorJson.message || 'Không thể cập nhật thông tin Giới thiệu về chúng tôi');
  }
  const json = await res.json();
  return json.data;
}

export function extractCoordsFromGoogleMapsUrl(
  url: string
): { lat: number; lng: number } | null {
  if (!url) return null;
  const patterns = [
    /@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/,
    /[?&](?:q|query|destination|ll|center)=(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/,
    /!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)/,
  ];
  for (const regex of patterns) {
    const match = url.match(regex);
    if (match) {
      const lat = parseFloat(match[1]);
      const lng = parseFloat(match[2]);
      if (
        Number.isFinite(lat) &&
        Number.isFinite(lng) &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180
      ) {
        return { lat, lng };
      }
    }
  }
  return null;
}
