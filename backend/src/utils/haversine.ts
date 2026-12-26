import { env } from '../config/env';
import { AppError } from './http';

/** Great-circle distance between two coordinates, in meters. */
export function calculateHaversineDistance(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const R = 6371000;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 + Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

export interface DeviceLocation {
  latitude?: number;
  longitude?: number;
  accuracy?: number;
  isMocked?: boolean;
}

/** Rejects missing, spoofed or imprecise device locations. */
export function requireTrustedLocation(loc: DeviceLocation): { latitude: number; longitude: number; accuracy: number } {
  if (loc.latitude === undefined || loc.longitude === undefined || loc.accuracy === undefined) {
    throw new AppError(400, 'LOCATION_REQUIRED', 'Your location is required. Please enable GPS and allow location access.');
  }
  if (loc.isMocked) {
    throw new AppError(403, 'MOCK_LOCATION', 'A fake/mock location app was detected. Disable it to continue.');
  }
  if (loc.accuracy > env.maxLocationAccuracyM) {
    throw new AppError(
      400,
      'LOCATION_INACCURATE',
      `Your GPS signal is too weak (±${Math.round(loc.accuracy)}m). Move near a window or wait a few seconds and try again.`,
    );
  }
  return { latitude: loc.latitude, longitude: loc.longitude, accuracy: loc.accuracy };
}

/**
 * Checks that the student is inside the classroom geofence. The student's GPS
 * accuracy is added as tolerance (capped at 50 m) to avoid rejecting students
 * who are actually present.
 */
export function assertInsideGeofence(
  center: { lat: number; lng: number; radiusM: number },
  loc: { latitude: number; longitude: number; accuracy: number },
): number {
  const distance = calculateHaversineDistance(center.lat, center.lng, loc.latitude, loc.longitude);
  const allowed = center.radiusM + Math.min(loc.accuracy, 50);
  if (distance > allowed) {
    throw new AppError(
      403,
      'OUTSIDE_GEOFENCE',
      `You appear to be ${Math.round(distance)}m away from the classroom. You must be in class to mark attendance.`,
    );
  }
  return distance;
}
