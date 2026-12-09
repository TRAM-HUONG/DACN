const { emitToUser } = require('../realtime/socket');
const { sendPushToUsers } = require('../realtime/fcm');

async function dispatchAcademicNotification({
  recipientCodes = [],
  notification = {},
}) {
  const uniqueCodes = Array.from(
    new Set(
      (Array.isArray(recipientCodes) ? recipientCodes : [recipientCodes])
        .map((c) => String(c || '').trim())
        .filter(Boolean)
    )
  );
  if (uniqueCodes.length === 0) return;

  const notificationId = String(
    notification.id ?? notification.MaThongBao ?? notification.MaCanhBao ?? ''
  ).trim();

  const payload = {
    id: notificationId || `${Date.now()}`,
    notificationId: notificationId || `${Date.now()}`,
    type: notification.type || 'academic_notice',
    senderRole: notification.senderRole || 'SYSTEM',
    maSinhVien: notification.maSinhVien || null,
    maLopHanhChinh: notification.maLopHanhChinh || null,
    title: notification.title || 'Thông báo mới',
    body: notification.body || '',
    createdAt: notification.createdAt || new Date().toISOString(),
  };

  // Phát real-time qua Socket.IO tới từng phòng user:<maNguoiDung>
  emitToUser(uniqueCodes, 'thong-bao:moi', payload);

  // Gửi thông báo đẩy qua FCM tới các token đã đăng ký
  await sendPushToUsers(uniqueCodes, {
    title: payload.title,
    body: payload.body,
    data: {
      notificationId: payload.notificationId,
      type: payload.type,
      senderRole: payload.senderRole,
      maSinhVien: payload.maSinhVien ? String(payload.maSinhVien) : '',
    },
  });
}

module.exports = {
  dispatchAcademicNotification,
};
