// Service Worker Firebase Cloud Messaging pour SmartPanier (Web PWA).
// Version alignée sur firebase_core_web 4.3.0 (Firebase JS SDK 13.4.0).
// Renseigner `appId` Web (1:112136437507:web:...) après ajout de l'app Web dans Firebase Console.
importScripts('https://www.gstatic.com/firebasejs/13.4.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/13.4.0/firebase-messaging-compat.js');

const smartPanierFirebaseConfig = {
  apiKey: 'AIzaSyCO2GTpYPeIyD8fsGhywZwfedWpq4Vk12k',
  authDomain: 'smartpanier-2eeb1.firebaseapp.com',
  projectId: 'smartpanier-2eeb1',
  storageBucket: 'smartpanier-2eeb1.firebasestorage.app',
  messagingSenderId: '112136437507',
  appId: '1:112136437507:web:9b744717cd37fd8f56f336',
};

if (smartPanierFirebaseConfig.appId) {
  firebase.initializeApp(smartPanierFirebaseConfig);
  const messaging = firebase.messaging();

  messaging.onBackgroundMessage((payload) => {
    const title = payload.notification?.title || payload.data?.title || 'SmartPanier';
    const body = payload.notification?.body || payload.data?.body || '';
    const listId = payload.data?.list_id || '';
    const targetUrl = listId
      ? `https://panierduo.pages.dev/?list_id=${encodeURIComponent(listId)}`
      : 'https://panierduo.pages.dev/';
    return self.registration.showNotification(title, {
      body,
      icon: '/icons/Icon-192.png?v=3',
      badge: '/icons/Icon-192.png?v=3',
      data: { url: targetUrl, list_id: listId },
    });
  });
}

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const listId = event.notification.data?.list_id || '';
  const targetUrl =
    event.notification.data?.url ||
    (listId
      ? `https://panierduo.pages.dev/?list_id=${encodeURIComponent(listId)}`
      : 'https://panierduo.pages.dev/');
  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((windowClients) => {
      for (const client of windowClients) {
        if (client.url.startsWith(self.location.origin) && 'focus' in client) {
          client.postMessage({
            type: 'SMARTPANIER_NOTIFICATION_CLICK',
            list_id: listId,
          });
          if ('navigate' in client && listId) {
            return client.navigate(targetUrl).then((c) => (c ? c.focus() : client.focus()));
          }
          return client.focus();
        }
      }
      return clients.openWindow(targetUrl);
    }),
  );
});
