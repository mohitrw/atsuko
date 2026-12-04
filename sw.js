/**
 * Atsuko - PWA Offline Service Worker (v173)
 * High-performance offline app shell caching with instant-update delivery.
 * Never caches user audio tracks, files, or database entries.
 */

const CACHE_NAME = 'atsuko-cache-v173';
const STATIC_ASSETS = [
  './',
  './index.html',
  './diag.html',
  './404.html',
  './manifest.json',
  './favicon.ico',
  './robots.txt',
  './sitemap.xml',
  './css/style.css',
  './css/rainyLyrics.css',
  './fonts/impact.ttf',
  './fonts/ariblk.ttf',
  './js/app.js',
  './js/player.js',
  './js/rainyLyrics.js',
  './js/fileManager.js',
  './js/id3Parser.js',
  './js/kwsEngine.js',
  './js/voiceAssistant.js',
  './js/atuSchema.js',
  './js/songFingerprint.js',
  './js/dataFolderService.js',
  './js/folderService.js',
  './js/lame.min.js',
  './js/recorderService.js',
  './js/onboardingWizard.js',
  './assets/atsuko-wake-sample.mp3',
  './assets/atsuko-wake-sample2.mp3',
  './assets/atsuko.svg',
  './assets/atsuko-no-cover-image.svg',
  './assets/atsuko-app-icon.svg',
  './assets/new%20navbar%20icons/bin%20new.svg',
  './assets/new%20navbar%20icons/explore%20all.svg',
  './assets/new%20navbar%20icons/home%20new.svg',
  './assets/new%20navbar%20icons/all%20songs%20new.svg',
  './assets/new%20navbar%20icons/playlist%20new.svg',
  './assets/ADD%20button%20with%20no%20BG.png',
  './assets/M%20logo.png',
  './assets/app%20icon%20main.png',
  './assets/App%20Icon%20Main%20for%20Mobile%20Only.png',
  './assets/Mlogo.png',
  './assets/Mlogowithbg.png',
  './assets/M%20logo%20for%20music%20items.png',
  './assets/Addbtn.png',
  './assets/Search.png',
  './assets/Settings.png',
  './assets/ProfilePic.png',
  './assets/Prevbtn.svg',
  './assets/Plausebtn.svg',
  './assets/Nxtbtn.svg',
  './assets/OptionsThreeDots.svg',
  './assets/Dark%20Mode/DarkModeNxtBtn.svg',
  './assets/Dark%20Mode/DarkModeOptionsbtn.svg',
  './assets/Dark%20Mode/DarkModePauseBtn.svg',
  './assets/Dark%20Mode/DarkModePrevBtn.svg',
  './assets/Dark%20Mode/DarkModeSearchIcon.png',
  './assets/Dark%20Mode/DarkModeSettings.png',
  './assets/Dark%20Mode/DarkModeThreeDots.png',
  './assets/icons/icon-72.png',
  './assets/icons/icon-96.png',
  './assets/icons/icon-128.png',
  './assets/icons/icon-144.png',
  './assets/icons/icon-152.png',
  './assets/icons/icon-192.png',
  './assets/icons/icon-384.png',
  './assets/icons/icon-512.png',
  './assets/icons/icon-maskable-192.png',
  './assets/icons/icon-maskable-512.png',
  './assets/LibraryItems/ArtistGraphicalBg.svg',
  './assets/LibraryItems/ArtistGraphicalFront.svg',
  './assets/LibraryItems/ArtistGraphicalMiddleCircle.svg',
  './assets/LibraryItems/RecorderWholeGraphicalInterface.svg',
  './assets/LibraryItems/FolderBg.svg',
  './assets/LibraryItems/FolderFilled.svg',
  './assets/LibraryItems/FolderTop.svg',
  './assets/LibraryItems/RecordingsUI/RecordingMain.svg',
  './assets/LibraryItems/RecordingsUI/StartRecordingBtn.svg',
  './assets/LibraryItems/RecordingsUI/StopRecordingBtn.svg',
  './assets/LibraryItems/RecordingsUI/NormalRedCircle.svg',
  './assets/LibraryItems/RecordingsUI/RedCircleWhileRecording.svg',
  './assets/LibraryItems/SongFullView.svg'
];

// Install Event - Pre-cache core assets safely and activate immediately
self.addEventListener('install', (e) => {
  self.skipWaiting();
  e.waitUntil(
    caches.open(CACHE_NAME).then(async (cache) => {
      await Promise.allSettled(
        STATIC_ASSETS.map((url) => cache.add(new Request(url, { cache: 'reload' })))
      );
    })
  );
});

// Activate Event - Immediately delete old obsolete caches & take over clients
self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys().then((keys) => {
      return Promise.all(
        keys.map((key) => {
          if (key !== CACHE_NAME) {
            console.log('[Atsuko SW] Purging old cache:', key);
            return caches.delete(key);
          }
        })
      );
    }).then(() => self.clients.claim())
  );
});

// Safe Client-Triggered Skip Waiting
self.addEventListener('message', (e) => {
  if (e.data && (e.data.type === 'SKIP_WAITING' || e.data === 'skipWaiting')) {
    self.skipWaiting();
  }
});

// Fetch Event - Smart Multi-Tier Strategy:
// 1. Navigation (HTML) & Manifest: Network-First (with no-cache check) so users ALWAYS get the latest deployed version, offline fallback
// 2. Scripts & Styles (.js, .css): Version-aware matching so query string bumps (?v=169) immediately pull newest code
// 3. Static Assets (images, fonts, audio): Exact version cache check with background revalidation
self.addEventListener('fetch', (e) => {
  // Skip non-GET, blob/data, external analytics, and feedback API requests
  if (
    e.request.method !== 'GET' ||
    e.request.url.startsWith('blob:') ||
    e.request.url.startsWith('data:') ||
    e.request.url.includes('googletagmanager.com') ||
    e.request.url.includes('google-analytics.com') ||
    e.request.url.includes('web3forms.com')
  ) {
    return;
  }

  const url = new URL(e.request.url);

  // Tier 1: Navigation / HTML document requests & Manifest -> Network-First
  const isNavigation = e.request.mode === 'navigate' ||
    e.request.destination === 'document' ||
    (e.request.headers.get('accept') && e.request.headers.get('accept').includes('text/html'));
  const isManifest = url.pathname.endsWith('manifest.json');

  if (isNavigation || isManifest) {
    e.respondWith(
      fetch(e.request, { cache: 'no-cache' })
        .then((networkResponse) => {
          if (networkResponse && networkResponse.status === 200) {
            const clone = networkResponse.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(e.request, clone));
          }
          return networkResponse;
        })
        .catch(async () => {
          // Offline fallback
          const cached = await caches.match(e.request) || await caches.match('./index.html') || await caches.match('./');
          return cached || new Response('Offline - Please reconnect to Atsuko', {
            status: 503,
            headers: { 'Content-Type': 'text/plain' }
          });
        })
    );
    return;
  }

  // Tier 2: App Code Scripts & CSS -> Version-aware matching
  const isAppCode = url.pathname.endsWith('.js') || url.pathname.endsWith('.css');
  if (isAppCode) {
    e.respondWith(
      caches.match(e.request).then((exactMatch) => {
        if (exactMatch) {
          // Revalidate in background
          fetch(e.request).then((netRes) => {
            if (netRes && netRes.status === 200) {
              caches.open(CACHE_NAME).then((cache) => cache.put(e.request, netRes));
            }
          }).catch(() => {});
          return exactMatch;
        }

        // Not in cache (new version query param): fetch from network first
        return fetch(e.request)
          .then((netRes) => {
            if (netRes && netRes.status === 200) {
              const clone = netRes.clone();
              caches.open(CACHE_NAME).then((cache) => cache.put(e.request, clone));
            }
            return netRes;
          })
          .catch(() => caches.match(e.request, { ignoreSearch: true }));
      })
    );
    return;
  }

  // Tier 3: Static Assets (Images, Icons, Fonts, Audio) -> Exact version match first, network fallback
  e.respondWith(
    caches.match(e.request).then((exactMatch) => {
      if (exactMatch) {
        // Revalidate in background
        fetch(e.request).then((networkResponse) => {
          if (networkResponse && networkResponse.status === 200) {
            caches.open(CACHE_NAME).then((cache) => cache.put(e.request, networkResponse));
          }
        }).catch(() => {});
        return exactMatch;
      }

      // If exact version not yet cached, fetch fresh from network
      return fetch(e.request).then((networkResponse) => {
        if (!networkResponse || networkResponse.status !== 200) {
          return networkResponse;
        }
        const clone = networkResponse.clone();
        caches.open(CACHE_NAME).then((cache) => cache.put(e.request, clone));
        return networkResponse;
      }).catch(() => caches.match(e.request, { ignoreSearch: true }));
    })
  );
});
