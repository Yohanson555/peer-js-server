# PeerJS Server

Конфигурация для развёртывания собственного сигнального сервера PeerJS на VPS. Подходит приложениям, использующим PeerJS для обмена данными, аудио и видео через WebRTC.

Клиент [PeerJS](https://github.com/peers/peerjs) и сервер [PeerServer](https://github.com/peers/peerjs-server) распространяются под MIT. Эта конфигурация запускает официальный npm-пакет `peer@1.0.2` на Node.js 24 и Caddy для HTTPS и WebSocket. База данных не нужна.

## Развёртывание

На VPS нужны Docker Engine и Docker Compose. Домен, например `peer.example.ru`, должен указывать на IP VPS. Откройте входящие TCP-порты 80 и 443; они должны быть свободны для Caddy. Порт 9000 остаётся внутри сети контейнеров. Если на VPS уже есть reverse proxy, подключите PeerServer к нему вместо второго сервиса на портах 80/443.

Клонируйте репозиторий на VPS:

```bash
git clone https://github.com/Yohanson555/peer-js-server.git
cd peer-js-server
cp .env.example .env
```

Замените `PEER_DOMAIN` в `.env` своим доменом. Все команды Docker Compose выполняйте из корня `peer-js-server`:

```bash
docker compose config --quiet
docker compose up -d --build
docker compose ps
docker compose logs --tail=50 peer caddy
```

Caddy получает и продлевает сертификат для указанного домена. Его данные хранятся в Docker volumes, поэтому переживают пересоздание контейнера.

Проверка HTTPS и HTTP API:

```bash
curl --fail https://peer.example.ru/peerjs
curl --fail https://peer.example.ru/peerjs/peerjs/id
```

Первый запрос возвращает описание сервера, второй — случайный идентификатор. В последнем URL первый `peerjs` — настроенный путь сервера, второй — стандартный ключ API PeerJS. HTTP-проверки подтверждают доступность API; соединение устройств нужно дополнительно проверить через приложение.

## Подключение клиентов PeerJS

В своём клиентском приложении установите библиотеку:

```bash
npm install peerjs
```

При создании клиента укажите домен сервера и путь, заданный в Dockerfile:

```javascript
import Peer from 'peerjs';

const peer = new Peer({
  host: 'peer.example.ru',
  port: 443,
  path: '/peerjs',
  secure: true,
});

peer.on('open', (id) => {
  console.log('Идентификатор клиента:', id);
});

peer.on('connection', (connection) => {
  connection.on('data', (data) => console.log('Получено:', data));
});

peer.on('error', (error) => console.error('Ошибка PeerJS:', error));
```

После события `open` клиент получает идентификатор. Передайте его другому участнику средствами своего приложения: тот сможет вызвать `peer.connect(id)`, дождаться события `open` у соединения и отправлять данные через `connection.send(...)`. Входящие соединения обрабатываются событием `connection`, как в примере выше.

Участники должны использовать один сигнальный сервер с одинаковыми `host`, `port`, `path` и ключом API. Здесь используется стандартный ключ `peerjs`, поэтому в примере он не указан. Для клиентской страницы на HTTPS используйте `secure: true`.

PeerServer помогает клиентам найти друг друга и обменяться параметрами соединения. После установления соединения данные передаются через WebRTC напрямую либо через TURN. Состояние приложения, аутентификацию пользователей, права доступа и обработку переподключений реализует само приложение.

Проверяйте подключение двух клиентов, передачу данных и восстановление соединения после отключения сети. Для проверки через интернет можно оставить одно устройство на Wi-Fi, а другое переключить на мобильную сеть.

## STUN и TURN

PeerServer отвечает только за знакомство устройств и не заменяет STUN/TURN. Клиенты PeerJS могут использовать встроенные публичные STUN/TURN-серверы. Свой PeerServer устраняет зависимость от публичного сервера сопряжения, но не меняет конфигурацию ICE на клиентах.

Если клиенты подключаются к сигнальному серверу, но WebRTC-соединение между ними не устанавливается, проверьте ICE/STUN/TURN. Для собственного STUN/TURN-сервера, например coturn, передайте список `iceServers` через параметр `config` при создании клиента:

```javascript
const peer = new Peer({
  host: 'peer.example.ru',
  port: 443,
  path: '/peerjs',
  secure: true,
  config: {
    iceServers: [
      { urls: 'stun:turn.example.ru:3478' },
      {
        urls: [
          'turn:turn.example.ru:3478?transport=udp',
          'turn:turn.example.ru:3478?transport=tcp',
        ],
        username: 'peer-user',
        credential: 'replace-me',
      },
    ],
  },
});
```

Замените адрес и учётные данные значениями реально настроенного сервера. При заданном списке встроенные ICE-серверы полностью заменяются. `config: { iceServers: [] }` отключает внешние ICE-серверы и подходит для проверки прямого соединения в доступной локальной сети. Если `config` не передан, используются настройки PeerJS по умолчанию. В этом репозитории развёртывается только PeerServer; STUN/TURN настраиваются отдельно.

Конфигурация клиента, включая учётные данные TURN, видна в браузере. Стандартный ключ API `peerjs` публичен и не заменяет аутентификацию пользователей приложения.

Остановить сервер, сохранив сертификаты, можно из корня `peer-js-server`:

```bash
docker compose down
```
