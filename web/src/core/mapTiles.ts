/**
 * Where map pictures come from, in one place. Today it is OpenStreetMap's own
 * server, which is best effort and may block heavy use (see
 * https://operations.osmfoundation.org/policies/tiles/). If map traffic grows,
 * change the url and attribution here (and TILE_URL in Android StreetMap.kt).
 * Keep the credit visible on the map and keep the referrer on page requests.
 */
export const TILE_SOURCE = {
  url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  maxZoom: 19,
  attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a>',
} as const
