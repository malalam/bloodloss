// BloodLoss offline shell (FR-165): caches index.html, host JS, shader and surface.wasm.
// Navigations are network-first with a cached fallback; assets are stale-while-revalidate.
const CACHE = "bloodloss-shell-v3"
const SHELL = [
  "./", "./index.html", "./manifest.webmanifest", "./icon-192.png", "./icon-512.png",
  "./js/host.js", "./js/window.js", "./js/render.js", "./js/abi.js", "./js/editor.js", "./js/trap.js",
  "./js/ui.wgsl", "./surface.wasm",
]
self.addEventListener("install", e => {
  e.waitUntil(caches.open(CACHE).then(cache =>
    Promise.all(SHELL.map(url => cache.add(url).catch(() => null)))
  ).then(() => self.skipWaiting()))
})
self.addEventListener("activate", e => {
  e.waitUntil(caches.keys().then(keys =>
    Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k)))
  ).then(() => self.clients.claim()))
})
self.addEventListener("fetch", e => {
  const req = e.request
  if (req.method !== "GET") return
  if (req.mode === "navigate") {
    e.respondWith(fetch(req).then(res => {
      const copy = res.clone()
      caches.open(CACHE).then(c => c.put("./index.html", copy)).catch(() => {})
      return res
    }).catch(() => caches.match("./index.html").then(hit => hit || caches.match("./"))))
    return
  }
  e.respondWith(caches.match(req).then(hit => {
    const net = fetch(req).then(res => {
      if (res && res.ok) { const copy = res.clone(); caches.open(CACHE).then(c => c.put(req, copy)).catch(() => {}) }
      return res
    }).catch(() => hit)
    return hit || net
  }))
})
