# PWA Support — Design Spec

**Date:** 2026-08-07  
**Status:** Approved  
**Scope:** Both frontends — React (`/Frontend`) and Angular (`/FrontendAngular`)

---

## Goals

- Make both frontends installable as a PWA (home screen / desktop)
- Cache the app shell so it loads instantly on repeat visits
- Show a subtle, dismissible in-app install banner
- Demonstrate idiomatic PWA integration per framework (learning contrast)

## Out of scope

- Offline data access (API responses are not cached)
- Background sync for mutations
- Push notifications

---

## 1. Icon Generation

**Tool:** `@vite-pwa/assets-generator` (CLI, dev dependency in `/Frontend`)

**Source:** `Frontend/public/favicon.svg`

**Output:**
- `Frontend/public/pwa-192x192.png`
- `Frontend/public/pwa-512x512.png`
- `FrontendAngular/public/pwa-192x192.png`
- `FrontendAngular/public/pwa-512x512.png`

Icons are generated once via `npx pwa-assets-generator --preset minimal Frontend/public/favicon.svg` and committed to the repo. Both manifests reference the same two sizes. No runtime or build-time icon generation dependency.

---

## 2. React PWA (`/Frontend`)

### 2.1 Service Worker

**Package:** `vite-plugin-pwa` (added to `devDependencies`)

**Strategy:** `generateSW` — Workbox auto-generates the service worker; no hand-written SW file.

**Cache strategy:** `StaleWhileRevalidate` for all static assets (JS, CSS, fonts, images). Navigation fallback to `index.html` for SPA routing.

**`vite.config.ts` additions:**
```ts
import { VitePWA } from 'vite-plugin-pwa'

VitePWA({
  registerType: 'autoUpdate',
  includeAssets: ['favicon.svg', 'pwa-192x192.png', 'pwa-512x512.png'],
  manifest: {
    name: 'RecipesApp',
    short_name: 'Recipes',
    description: 'AI-powered cooking recipes and meal planning',
    theme_color: '#ffffff',
    background_color: '#ffffff',
    display: 'standalone',
    start_url: '/',
    icons: [
      { src: 'pwa-192x192.png', sizes: '192x192', type: 'image/png' },
      { src: 'pwa-512x512.png', sizes: '512x512', type: 'image/png', purpose: 'any maskable' },
    ],
  },
  workbox: {
    globPatterns: ['**/*.{js,css,html,ico,png,svg,woff2}'],
    runtimeCaching: [
      {
        urlPattern: /^\/index\.html$/,
        handler: 'NetworkFirst',
      },
    ],
  },
})
```

### 2.2 Install Banner

**Hook:** `src/hooks/useInstallPrompt.ts`

- Listens for the browser `beforeinstallprompt` event
- Stores the deferred event in a `ref`
- Reads/writes a `pwa-install-dismissed` key in `localStorage` to suppress after dismiss
- Exposes: `isReady: boolean`, `install(): Promise<void>`, `dismiss(): void`

**Component:** `src/components/ui/InstallBanner.tsx`

- Fixed bottom bar, full width, low visual weight (sits below the main nav)
- "Add to home screen" call-to-action + dismiss (×) button
- Only renders when `isReady` is true
- Fully translated via `react-i18next` (keys under `common.installBanner.*`)

**Placement:** Imported and rendered in the root layout component, above the router outlet.

---

## 3. Angular PWA (`/FrontendAngular`)

### 3.1 Service Worker

**Package:** `@angular/service-worker` (runtime dependency)

**Angular CLI integration:**
- `angular.json` production build config: `"serviceWorker": true`, `"ngswConfigPath": "ngsw-config.json"`
- `provideServiceWorker('ngsw-worker.js', { enabled: !isDevMode(), registrationStrategy: 'registerWhenStable:30000' })` added to `app.config.ts`

**`ngsw-config.json`:**
```json
{
  "$schema": "./node_modules/@angular/service-worker/config/schema.json",
  "index": "/index.html",
  "assetGroups": [
    {
      "name": "app-shell",
      "installMode": "prefetch",
      "updateMode": "prefetch",
      "resources": {
        "files": ["/favicon.ico", "/index.html", "/*.css", "/*.js"]
      }
    },
    {
      "name": "assets",
      "installMode": "lazy",
      "updateMode": "prefetch",
      "resources": {
        "files": ["/pwa-192x192.png", "/pwa-512x512.png", "/i18n/*.json"]
      }
    }
  ]
}
```

**Web app manifest** (`public/manifest.webmanifest`):
```json
{
  "name": "RecipesApp",
  "short_name": "Recipes",
  "description": "AI-powered cooking recipes and meal planning",
  "theme_color": "#ffffff",
  "background_color": "#ffffff",
  "display": "standalone",
  "start_url": "/",
  "icons": [
    { "src": "pwa-192x192.png", "sizes": "192x192", "type": "image/png" },
    { "src": "pwa-512x512.png", "sizes": "512x512", "type": "image/png", "purpose": "any maskable" }
  ]
}
```

Linked from `index.html` via `<link rel="manifest" href="manifest.webmanifest">`.

### 3.2 Install Banner

**Store:** `src/app/core/install-prompt.store.ts`

- Standalone signal store (`signal<BeforeInstallPromptEvent | null>(null)`)
- Registers a one-time `beforeinstallprompt` listener via `APP_INITIALIZER` token (cleaner than `effect()` for a one-time window event registration)
- `canInstall`: `computed(() => _prompt() !== null && !_dismissed())`
- `_dismissed`: read from `localStorage` on init, written on `dismiss()`
- Methods: `install(): Promise<void>`, `dismiss(): void`

**Component:** `src/app/shared/ui/install-banner/install-banner.component.ts`

- Standalone, `OnPush`
- Injects `InstallPromptStore` via `inject()`
- Template uses `@if (store.canInstall())` guard
- Same UX as React banner: fixed bottom bar, translated via `translate` pipe (keys under `common.installBanner.*`)
- Added to `AppComponent` template

---

## 4. Translation Keys

Both `Frontend/src/locales/{bg,en}.json` and `FrontendAngular/public/i18n/{bg,en}.json` gain:

```json
"common": {
  "installBanner": {
    "message": "Install RecipesApp for quick access",
    "install": "Install",
    "dismiss": "Not now"
  }
}
```

Bulgarian translations (`bg.json`):
```json
"common": {
  "installBanner": {
    "message": "Инсталирай RecipesApp за бърз достъп",
    "install": "Инсталирай",
    "dismiss": "Не сега"
  }
}
```

---

## 5. Testing Approach

- PWA installability verified manually in Chromium (DevTools → Application → Manifest + Service Workers)
- Lighthouse PWA audit run against the production build of both apps
- Install banner tested by mocking `beforeinstallprompt` in the browser console
- No automated unit tests for the SW itself (Workbox/ngsw are framework-tested)
- `useInstallPrompt` hook tested with a mock event in Vitest (React)
- `InstallPromptStore` signal logic tested directly in Vitest (Angular)

---

## 6. File Changelist Summary

| File | Change |
|------|--------|
| `Frontend/vite.config.ts` | Add `VitePWA` plugin |
| `Frontend/src/hooks/useInstallPrompt.ts` | New hook |
| `Frontend/src/components/ui/InstallBanner.tsx` | New component |
| `Frontend/src/locales/en.json` | Add `installBanner` keys |
| `Frontend/src/locales/bg.json` | Add `installBanner` keys |
| `Frontend/public/pwa-192x192.png` | Generated icon |
| `Frontend/public/pwa-512x512.png` | Generated icon |
| `FrontendAngular/angular.json` | Enable `serviceWorker` in prod build |
| `FrontendAngular/src/app.config.ts` | Add `provideServiceWorker` |
| `FrontendAngular/ngsw-config.json` | New file |
| `FrontendAngular/public/manifest.webmanifest` | New file |
| `FrontendAngular/src/index.html` | Add manifest link tag |
| `FrontendAngular/src/app/core/install-prompt.store.ts` | New signal store |
| `FrontendAngular/src/app/shared/ui/install-banner/install-banner.component.ts` | New component |
| `FrontendAngular/public/i18n/en.json` | Add `installBanner` keys |
| `FrontendAngular/public/i18n/bg.json` | Add `installBanner` keys |
| `FrontendAngular/public/pwa-192x192.png` | Generated icon |
| `FrontendAngular/public/pwa-512x512.png` | Generated icon |
