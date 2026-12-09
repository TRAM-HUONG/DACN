const nganhHocRepo = require('../repositories/nganhhocrepository');

class NganhHocController {
  async getDanhSach(req, res) {
    try {
      const { q = '', maKhoa = '' } = req.query;
      const data = await nganhHocRepo.findAll({ q, maKhoa });
      return res.json({
        success: true,
        data,
      });
    } catch (err) {
      console.error('Lỗi getDanhSach ngành học:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi máy chủ khi tra cứu danh sách ngành học',
      });
    }
  }

  async getChiTiet(req, res) {
    try {
      const { maNganh } = req.params;
      const data = await nganhHocRepo.findById(maNganh);

      if (!data) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy ngành đào tạo',
        });
      }

      return res.json({
        success: true,
        data,
      });
    } catch (err) {
      console.error('Lỗi getChiTiet ngành học:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi máy chủ khi lấy chi tiết ngành đào tạo',
      });
    }
  }
}

module.exports = new NganhHocController();