(function () {
  const PUSH_SW_URL = '/push/sw.js';
  const PUSH_SW_SCOPE = '/push/';
  let pendingTab = extractTabFromUrl(window.location.href) || '';

  function extractTabFromUrl(rawUrl) {
    if (!rawUrl || typeof rawUrl !== 'string') return '';
    try {
      const parsed = new URL(rawUrl, window.location.origin);
      const fromSearch = parsed.searchParams.get('tab');
      if (fromSearch) return fromSearch;
      const hash = parsed.hash || '';
      const qIdx = hash.indexOf('?');
      if (qIdx >= 0) {
        const hashParams = new URLSearchParams(hash.slice(qIdx + 1));
        return hashParams.get('tab') || '';
      }
    } catch (_) {}
    return '';
  }

  function urlBase64ToUint8Array(base64String) {
    const padding = '='.repeat((4 - (base64String.length % 4)) % 4);
    const base64 = (base64String + padding).replace(/-/g, '+').replace(/_/g, '/');
    const rawData = window.atob(base64);
    const outputArray = new Uint8Array(rawData.length);
    for (let i = 0; i < rawData.length; ++i) {
      outputArray[i] = rawData.charCodeAt(i);
    }
    return outputArray;
  }

  function detectIos() {
    const ua = navigator.userAgent || '';
    const isIosUa = /iPad|iPhone|iPod/.test(ua);
    const isTouchMac = navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1;
    return isIosUa || isTouchMac;
  }

  function detectStandalone() {
    try {
      if (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) {
        return true;
      }
      if (navigator.standalone === true) return true;
    } catch (_) {}
    return false;
  }

  function isPushApiSupported() {
    return (
      typeof Notification !== 'undefined' &&
      'serviceWorker' in navigator &&
      'PushManager' in window
    );
  }

  async function cleanupLegacyPushSw() {
    if (!('serviceWorker' in navigator) || !navigator.serviceWorker.getRegistrations) {
      return;
    }
    try {
      const regs = await navigator.serviceWorker.getRegistrations();
      await Promise.allSettled(
        regs.map((reg) => {
          const urls = [
            reg.active && reg.active.scriptURL,
            reg.waiting && reg.waiting.scriptURL,
            reg.installing && reg.installing.scriptURL,
          ].filter(Boolean);
          const isLegacy = urls.some((u) => {
            try {
              return new URL(u).pathname === '/push-sw.js';
            } catch (_) {
              return u.endsWith('/push-sw.js');
            }
          });
          if (isLegacy) {
            return reg.unregister();
          }
          return Promise.resolve(false);
        })
      );
    } catch (_) {}
  }

  async function waitForActiveWorker(reg) {
    if (!reg) return null;
    if (reg.active && reg.active.state === 'activated') {
      return reg;
    }
    const candidate = reg.installing || reg.waiting || reg.active;
    if (!candidate) return reg;
    if (candidate.state === 'activated') return reg;

    await new Promise((resolve) => {
      let done = false;
      const finish = () => {
        if (done) return;
        done = true;
        resolve();
      };
      const timer = setTimeout(finish, 8000);
      candidate.addEventListener('statechange', () => {
        if (candidate.state === 'activated' || candidate.state === 'redundant') {
          clearTimeout(timer);
          finish();
        }
      });
    });

    return reg;
  }

  async function getPushRegistration() {
    if (!('serviceWorker' in navigator)) return null;
    try {
      await cleanupLegacyPushSw();
      let reg = await navigator.serviceWorker.getRegistration(PUSH_SW_SCOPE);
      if (!reg) {
        reg = await navigator.serviceWorker.register(PUSH_SW_URL, {
          scope: PUSH_SW_SCOPE,
          updateViaCache: 'none',
        });
      } else {
        reg.update().catch(() => {});
      }
      return await waitForActiveWorker(reg);
    } catch (_) {
      return null;
    }
  }

  if ('serviceWorker' in navigator && navigator.serviceWorker.addEventListener) {
    navigator.serviceWorker.addEventListener('message', (event) => {
      const data = event && event.data;
      if (!data || data.type !== 'MYABSENSI_OPEN_URL') return;
      const targetUrl = data.url || '/#/wali';
      const tab = extractTabFromUrl(targetUrl);
      if (tab) {
        pendingTab = tab;
      }
      try {
        if (typeof targetUrl === 'string' && targetUrl.startsWith('/#')) {
          const desiredHash = targetUrl.slice(1);
          if (window.location.hash !== desiredHash) {
            window.location.hash = desiredHash;
          }
        }
      } catch (_) {}
      if (tab && typeof window.__myAbsensiOnDeepLinkTab === 'function') {
        try {
          window.__myAbsensiOnDeepLinkTab(tab);
          pendingTab = '';
        } catch (_) {}
      }
    });
  }

  window.myAbsensiPush = {
    getPermission: function () {
      if (typeof Notification === 'undefined') return 'unsupported';
      return Notification.permission || 'default';
    },

    getEnvironmentInfo: async function () {
      const permission =
        typeof Notification === 'undefined' ? 'unsupported' : Notification.permission || 'default';
      const pushSupported = isPushApiSupported();
      const secureContext = Boolean(window.isSecureContext);
      const isIos = detectIos();
      const isStandalone = detectStandalone();
      let hasSubscription = false;

      if (pushSupported && secureContext) {
        try {
          const reg = await navigator.serviceWorker.getRegistration(PUSH_SW_SCOPE);
          if (reg && reg.pushManager) {
            const sub = await reg.pushManager.getSubscription();
            hasSubscription = Boolean(sub);
          }
        } catch (_) {}
      }

      return JSON.stringify({
        permission: permission,
        pushSupported: pushSupported,
        isSecureContext: secureContext,
        isIos: isIos,
        isStandalone: isStandalone,
        hasSubscription: hasSubscription,
      });
    },

    requestAndSubscribe: async function (vapidPublicKey) {
      try {
        if (!isPushApiSupported()) {
          return JSON.stringify({
            permission: typeof Notification !== 'undefined' ? Notification.permission : 'unsupported',
            subscription: null,
            error: 'UNSUPPORTED',
          });
        }
        if (!window.isSecureContext) {
          return JSON.stringify({
            permission: Notification.permission || 'default',
            subscription: null,
            error: 'INSECURE_CONTEXT',
          });
        }

        let permission = Notification.permission;
        if (permission === 'default') {
          permission = await Notification.requestPermission();
        }
        if (permission !== 'granted') {
          return JSON.stringify({
            permission: permission,
            subscription: null,
            error: permission === 'denied' ? 'PERMISSION_DENIED' : 'PERMISSION_DISMISSED',
          });
        }

        const reg = await getPushRegistration();
        if (!reg || !reg.pushManager || !vapidPublicKey) {
          return JSON.stringify({
            permission: permission,
            subscription: null,
            error: !vapidPublicKey ? 'MISSING_VAPID_KEY' : 'SW_REGISTRATION_FAILED',
          });
        }

        const appServerKey = urlBase64ToUint8Array(vapidPublicKey);
        let sub = await reg.pushManager.getSubscription();
        if (!sub) {
          sub = await reg.pushManager.subscribe({
            userVisibleOnly: true,
            applicationServerKey: appServerKey,
          });
        } else {
          // Pastikan key cocok; bila berubah, subscribe ulang secara bersih.
          try {
            const existingKey = sub.options && sub.options.applicationServerKey;
            if (existingKey) {
              const existingBytes = new Uint8Array(existingKey);
              let mismatch = existingBytes.length !== appServerKey.length;
              if (!mismatch) {
                for (let i = 0; i < existingBytes.length; i++) {
                  if (existingBytes[i] !== appServerKey[i]) {
                    mismatch = true;
                    break;
                  }
                }
              }
              if (mismatch) {
                await sub.unsubscribe().catch(() => {});
                sub = await reg.pushManager.subscribe({
                  userVisibleOnly: true,
                  applicationServerKey: appServerKey,
                });
              }
            }
          } catch (_) {}
        }

        return JSON.stringify({
          permission: permission,
          subscription: sub ? sub.toJSON() : null,
          error: null,
        });
      } catch (err) {
        return JSON.stringify({
          permission: typeof Notification !== 'undefined' ? Notification.permission : 'unsupported',
          subscription: null,
          error: (err && err.message) || 'SUBSCRIBE_FAILED',
        });
      }
    },

    getCurrentEndpoint: async function () {
      try {
        if (!('serviceWorker' in navigator)) return '';
        const reg = await navigator.serviceWorker.getRegistration(PUSH_SW_SCOPE);
        if (!reg || !reg.pushManager) return '';
        const sub = await reg.pushManager.getSubscription();
        return (sub && sub.endpoint) || '';
      } catch (_) {
        return '';
      }
    },

    unsubscribeCurrent: async function () {
      try {
        if (!('serviceWorker' in navigator)) return '';
        const reg = await navigator.serviceWorker.getRegistration(PUSH_SW_SCOPE);
        if (!reg || !reg.pushManager) return '';
        const sub = await reg.pushManager.getSubscription();
        if (!sub) return '';
        const endpoint = sub.endpoint || '';
        await sub.unsubscribe().catch(() => {});
        return endpoint;
      } catch (_) {
        return '';
      }
    },

    consumePendingTab: function () {
      const tab = pendingTab || extractTabFromUrl(window.location.href) || '';
      pendingTab = '';
      return tab;
    },

    registerTabListener: function (callback) {
      if (typeof callback === 'function') {
        window.__myAbsensiOnDeepLinkTab = callback;
      }
    },

    showLocalNotification: async function (title, body, tag, url, renotify) {
      try {
        if (typeof Notification === 'undefined' || Notification.permission !== 'granted') {
          return false;
        }
        const reg = await getPushRegistration();
        const options = {
          body: body,
          icon: '/icons/Icon-192.png',
          badge: '/favicon.png',
          tag: tag || 'myabsensi-notif',
          renotify: Boolean(renotify),
          requireInteraction: true,
          silent: false,
          vibrate: [250, 100, 250],
          timestamp: Date.now(),
          actions: [{ action: 'review', title: 'Tinjau Sekarang' }],
          data: { url: url || '/#/wali' },
        };
        if (reg && reg.showNotification) {
          await reg.showNotification(title, options);
          return true;
        }
        new Notification(title, options);
        return true;
      } catch (_) {
        return false;
      }
    },
  };
})();
