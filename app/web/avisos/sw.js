// Issue #87: avisos do Tatu com o app fechado (Web Push).
// Fica numa pasta própria (escopo "avisos/") para não brigar com o
// service worker do Flutter, que se desregistra sozinho.
'use strict';

const raizDoApp = new URL('../', self.location).href;
const icone = new URL('../icons/Icon-192.png', self.location).href;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

self.addEventListener('push', (e) => {
  let a = {};
  try {
    a = e.data ? e.data.json() : {};
  } catch (_) {
    a = {};
  }
  e.waitUntil((async () => {
    // App aberto e na frente: ele mesmo mostra (som do chamado, chat...).
    const janelas = await self.clients.matchAll({
      type: 'window',
      includeUncontrolled: true,
    });
    if (janelas.some((j) => j.focused && j.visibilityState === 'visible')) {
      return;
    }
    const dados = a.dados || {};
    // RN-340: o chamado deixou de estar disponível: tira o aviso dele.
    if (dados.tela === 'chamado_fim') {
      const abertos = await self.registration.getNotifications({ tag: a.tag });
      abertos.forEach((n) => n.close());
      return;
    }
    await self.registration.showNotification(a.titulo || 'tatu', {
      body: a.corpo || '',
      tag: a.tag,
      renotify: Boolean(a.tag),
      icon: icone,
      badge: icone,
      data: dados,
      // O chamado fica na tela até a pessoa tocar ou dispensar.
      requireInteraction: dados.tela === 'chamado',
      vibrate: [200, 100, 200],
    });
  })());
});

// Tocar no aviso abre o app (ou traz para a frente o que já está aberto).
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  e.waitUntil((async () => {
    const janelas = await self.clients.matchAll({
      type: 'window',
      includeUncontrolled: true,
    });
    const aberta = janelas.find((j) => j.url.startsWith(raizDoApp));
    if (aberta) {
      await aberta.focus();
      return;
    }
    await self.clients.openWindow(raizDoApp);
  })());
});
