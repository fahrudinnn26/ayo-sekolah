/**
 * Service Worker ringan untuk Web App Pendamping Ayo Sekolah (`docs/`).
 * Strategi: Network-First untuk aset statis ringan same-origin saja.
 *
 * ATURAN KEAMANAN & KUOTA:
 * - JANGAN cache video MP4 besar atau Range request.
 * - JANGAN cache request Firebase Auth / Cloud Firestore / Google APIs / GitHub API
 *   agar data sekolah, ulasan, dan autentikasi selalu live.
 */

const CACHE_NAME = 'ayo-sekolah-static-v2.3.1';

const PRECACHE_ASSETS = [
  './',
  './index.html',
  './css/style.css',
  './js/theme.js',
  './js/advisor.js',
  './js/landing.js',
  './js/firebase-config.js',
  './data/schools-fallback.json',
  './assets/app_icon.png',
  './manifest.json',
];

const BLOCKED_HOST_PATTERNS = [
  'firestore.googleapis.com',
  'firebase.googleapis.com',
  'identitytoolkit.googleapis.com',
  'securetoken.googleapis.com',
  'firebaseinstallations.googleapis.com',
  'firebasestorage.googleapis.com',
  'api.github.com',
  'api.cloudinary.com',
];

function isCacheableStaticRequest(request) {
  if (request.method !== 'GET') return false;
  if (request.headers.has('range')) return false;

  let url;
  try {
    url = new URL(request.url);
  } catch {
    return false;
  }

  if (url.protocol !== 'http:' && url.protocol !== 'https:') return false;

  // Hanya cache same-origin agar Firebase, GitHub, tile peta, & Cloudinary selalu live
  if (url.origin !== self.location.origin) return false;

  const hostLower = url.hostname.toLowerCase();
  if (BLOCKED_HOST_PATTERNS.some((h) => hostLower.includes(h))) return false;

  const pathLower = url.pathname.toLowerCase();
  // Jangan pernah cache video besar atau admin.html
  if (
    pathLower.endsWith('.mp4') ||
    pathLower.endsWith('.webm') ||
    pathLower.endsWith('.mov') ||
    pathLower.endsWith('/admin.html') ||
    pathLower.endsWith('/admin.js')
  ) {
    return false;
  }

  return true;
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE_NAME)
      .then((cache) => cache.addAll(PRECACHE_ASSETS))
      .catch(() => undefined)
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys
            .filter((key) => key !== CACHE_NAME)
            .map((key) => caches.delete(key)),
        ),
      )
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (!isCacheableStaticRequest(request)) return;

  event.respondWith(
    fetch(request)
      .then((networkResponse) => {
        if (networkResponse && networkResponse.ok && networkResponse.status === 200) {
          const clone = networkResponse.clone();
          caches
            .open(CACHE_NAME)
            .then((cache) => cache.put(request, clone))
            .catch(() => undefined);
        }
        return networkResponse;
      })
      .catch(() =>
        caches.match(request).then((cached) => {
          if (cached) return cached;
          if (request.mode === 'navigate') {
            return caches.match('./index.html');
          }
          return new Response('', { status: 503, statusText: 'Offline' });
        }),
      ),
  );
});
