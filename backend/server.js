const http = require('http');
const app = require('./src/app');
const { initSocket } = require('./src/realtime/socket');

const PORT = process.env.PORT || 8080;
const server = http.createServer(app);
initSocket(server);

server.listen(PORT, '0.0.0.0', () => {
  console.log(`Server đang chạy tại http://0.0.0.0:${PORT}`);
});