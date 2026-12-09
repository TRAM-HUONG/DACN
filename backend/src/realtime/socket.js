const { Server } = require('socket.io');

let ioInstance = null;

function initSocket(httpServer) {
  ioInstance = new Server(httpServer, {
    cors: {
      origin: '*',
      methods: ['GET', 'POST', 'PUT'],
    },
  });

  ioInstance.on('connection', (socket) => {
    const rawUser =
      socket.handshake.auth?.userCode ||
      socket.handshake.query?.userCode ||
      '';
    const userCode = String(rawUser).trim();

    if (userCode) {
      socket.join(`user:${userCode}`);
    }

    socket.on('register-user', (code) => {
      const normalized = String(code || '').trim();
      if (normalized) {
        socket.join(`user:${normalized}`);
      }
    });
  });

  return ioInstance;
}

function emitToUser(userCodes, eventName, payload) {
  if (!ioInstance) return;
  const list = Array.isArray(userCodes) ? userCodes : [userCodes];
  const uniqueRooms = new Set();

  for (const code of list) {
    if (code) uniqueRooms.add(`user:${String(code).trim()}`);
  }

  for (const room of uniqueRooms) {
    ioInstance.to(room).emit(eventName, payload);
  }
}

module.exports = {
  initSocket,
  emitToUser,
};