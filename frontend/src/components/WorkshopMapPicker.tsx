import React, { useEffect, useRef, useState } from 'react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import { LocateFixed, Search, ExternalLink } from '@/components/icons';

interface WorkshopMapPickerProps {
  latitude: number;
  longitude: number;
  address: string;
  onChangeCoordinates: (lat: number, lng: number) => void;
  onSyncMapUrl?: (lat: number, lng: number) => void;
}

const DEFAULT_LAT = 10.854611;
const DEFAULT_LNG = 106.703212;

function createPinIcon(): L.DivIcon {
  return L.divIcon({
    className: 'workshop-picker-pin-wrapper',
    html: `
      <div class="workshop-picker-pin-badge">Xưởng Inverter LikeNew</div>
      <div class="workshop-picker-pin-dot"></div>
    `,
    iconSize: [180, 46],
    iconAnchor: [90, 42],
  });
}

export const WorkshopMapPicker: React.FC<WorkshopMapPickerProps> = ({
  latitude,
  longitude,
  address,
  onChangeCoordinates,
  onSyncMapUrl,
}) => {
  const safeLat = Number.isFinite(latitude) ? latitude : DEFAULT_LAT;
  const safeLng = Number.isFinite(longitude) ? longitude : DEFAULT_LNG;

  const containerRef = useRef<HTMLDivElement>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markerRef = useRef<L.Marker | null>(null);
  const initialCoordsRef = useRef({ lat: safeLat, lng: safeLng });
  const onChangeRef = useRef(onChangeCoordinates);

  const [searching, setSearching] = useState(false);
  const [searchStatus, setSearchStatus] = useState<string | null>(null);

  useEffect(() => {
    onChangeRef.current = onChangeCoordinates;
  }, [onChangeCoordinates]);

  useEffect(() => {
    const el = containerRef.current;
    if (!el || mapRef.current) return;

    const { lat: initLat, lng: initLng } = initialCoordsRef.current;
    const map = L.map(el, {
      center: [initLat, initLng],
      zoom: 16,
      zoomControl: true,
    });

    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '&copy; OpenStreetMap',
      maxZoom: 19,
    }).addTo(map);

    const marker = L.marker([initLat, initLng], {
      draggable: true,
      icon: createPinIcon(),
    }).addTo(map);

    const emitPosition = (pos: L.LatLng) => {
      const nextLat = Number(pos.lat.toFixed(6));
      const nextLng = Number(pos.lng.toFixed(6));
      onChangeRef.current(nextLat, nextLng);
    };

    marker.on('dragend', () => {
      emitPosition(marker.getLatLng());
      setSearchStatus(null);
    });

    map.on('click', (evt: L.LeafletMouseEvent) => {
      marker.setLatLng(evt.latlng);
      emitPosition(evt.latlng);
      setSearchStatus(null);
    });

    mapRef.current = map;
    markerRef.current = marker;

    const resizeTimer = window.setTimeout(() => {
      map.invalidateSize();
    }, 260);

    const observer = new ResizeObserver(() => {
      map.invalidateSize();
    });
    observer.observe(el);

    return () => {
      window.clearTimeout(resizeTimer);
      observer.disconnect();
      map.remove();
      mapRef.current = null;
      markerRef.current = null;
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const marker = markerRef.current;
    if (!map || !marker) return;

    const current = marker.getLatLng();
    if (
      Math.abs(current.lat - safeLat) > 1e-6 ||
      Math.abs(current.lng - safeLng) > 1e-6
    ) {
      marker.setLatLng([safeLat, safeLng]);
      map.panTo([safeLat, safeLng], { animate: true });
    }
  }, [safeLat, safeLng]);

  const handleSearchAddress = async () => {
    const query = address.trim();
    if (!query) {
      setSearchStatus('Vui lòng nhập địa chỉ trung tâm kỹ thuật ở trên trước khi tìm.');
      return;
    }
    setSearching(true);
    setSearchStatus(null);
    try {
      const url = `https://nominatim.openstreetmap.org/search?format=json&limit=1&q=${encodeURIComponent(
        query
      )}`;
      const res = await fetch(url, {
        headers: { Accept: 'application/json' },
      });
      if (!res.ok) {
        throw new Error('Không thể tra cứu địa chỉ lúc này');
      }
      const items = (await res.json()) as Array<{ lat: string; lon: string }>;
      if (!items || items.length === 0) {
        setSearchStatus(
          'Không tìm thấy tọa độ chính xác cho địa chỉ này. Hãy kéo thả ghim trực tiếp trên bản đồ.'
        );
        return;
      }
      const foundLat = Number(parseFloat(items[0].lat).toFixed(6));
      const foundLng = Number(parseFloat(items[0].lon).toFixed(6));
      onChangeCoordinates(foundLat, foundLng);
      mapRef.current?.setView([foundLat, foundLng], 17, { animate: true });
      setSearchStatus('Đã định vị theo địa chỉ. Bạn có thể kéo ghim để tinh chỉnh thêm.');
    } catch {
      setSearchStatus('Không kết nối được dịch vụ tìm địa chỉ. Vui lòng kéo ghim trực tiếp.');
    } finally {
      setSearching(false);
    }
  };

  const handleResetDefault = () => {
    onChangeCoordinates(DEFAULT_LAT, DEFAULT_LNG);
    mapRef.current?.setView([DEFAULT_LAT, DEFAULT_LNG], 16, { animate: true });
    setSearchStatus(null);
  };

  return (
    <div className="workshop-map-picker">
      <div className="workshop-map-picker-toolbar">
        <span className="workshop-map-picker-hint">
          Kéo thả ghim hoặc bấm lên bản đồ để chọn vị trí xưởng hiển thị trên App Mobile
        </span>
        <div className="workshop-map-picker-actions">
          <button
            type="button"
            className="btn-map-tool"
            onClick={handleSearchAddress}
            disabled={searching}
            title="Tìm vị trí trên bản đồ theo ô Địa chỉ trung tâm kỹ thuật"
          >
            <Search size={13} />
            {searching ? 'Đang tìm...' : 'Tìm theo địa chỉ'}
          </button>
          <button
            type="button"
            className="btn-map-tool"
            onClick={handleResetDefault}
            title="Đưa ghim về tọa độ mặc định của xưởng"
          >
            <LocateFixed size={13} />
            Mặc định
          </button>
          {onSyncMapUrl && (
            <button
              type="button"
              className="btn-map-tool btn-map-tool-primary"
              onClick={() => onSyncMapUrl(safeLat, safeLng)}
              title="Cập nhật đường dẫn Google Maps khớp với tọa độ ghim đang chọn"
            >
              <ExternalLink size={13} />
              Đồng bộ link Maps
            </button>
          )}
        </div>
      </div>

      <div ref={containerRef} className="workshop-map-picker-canvas" />

      {searchStatus && (
        <div className="workshop-map-picker-status">{searchStatus}</div>
      )}
    </div>
  );
};
