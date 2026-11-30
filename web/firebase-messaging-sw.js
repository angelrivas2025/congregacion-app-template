/* Firebase Cloud Messaging - Service Worker para web */
/* PLANTILLA: completa con los valores de tu proyecto Firebase. */
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'PLACEHOLDER_WEB_API_KEY',
  authDomain: 'PLACEHOLDER.firebaseapp.com',
  projectId: 'PLACEHOLDER_PROJECT_ID',
  storageBucket: 'PLACEHOLDER_PROJECT_ID.firebasestorage.app',
  messagingSenderId: 'PLACEHOLDER_SENDER_ID',
  appId: 'PLACEHOLDER_WEB_APP_ID',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log('[FCM] Mensaje en background:', payload);
  const title = payload.notification?.title ?? 'App';
  const options = {
    body: payload.notification?.body ?? '',
    data: payload.data ?? {},
  };
  self.registration.showNotification(title, options);
});