const khoaRepo = require('../repositories/khoarepository');

class KhoaController {
  async getDanhSach(req, res) {
    try {
      const data = await khoaRepo.findAll();
      return res.json({
        success: true,
        data,
      });
    } catch (err) {
      console.error('Lỗi getDanhSach khoa:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi máy chủ khi lấy danh sách khoa',
      });
    }
  }
}

module.exports = new KhoaController();