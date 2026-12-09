// backend/src/controllers/vanban.controller.js
const path = require('path');
const fs = require('fs');
const vanBanRepo = require('../repositories/vanbanrepository');

const UPLOAD_DIR = path.join(__dirname, '../../uploads/van-ban');

class VanBanController {
  async getDanhSach(req, res) {
    try {
      const { q = '', loai = '' } = req.query;
      const data = await vanBanRepo.findAll({ q, loai });
      return res.json({ success: true, data });
    } catch (err) {
      console.error('Lỗi getDanhSach văn bản:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi máy chủ khi lấy danh sách văn bản',
      });
    }
  }

  async getChiTiet(req, res) {
    try {
      const item = await vanBanRepo.findById(req.params.id);
      if (!item) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy văn bản',
        });
      }
      return res.json({ success: true, data: item });
    } catch (err) {
      console.error('Lỗi getChiTiet văn bản:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi máy chủ khi lấy chi tiết văn bản',
      });
    }
  }

  async taiFile(req, res) {
    try {
      const item = await vanBanRepo.findById(req.params.id);
      if (!item || !item.tenFileDinhKem) {
        return res.status(404).json({
          success: false,
          message: 'Văn bản không có file đính kèm',
        });
      }

      const safeName = path.basename(item.tenFileDinhKem);
      const fullPath = path.join(UPLOAD_DIR, safeName);

      if (!fs.existsSync(fullPath)) {
        return res.status(404).json({
          success: false,
          message: 'File đính kèm chưa tồn tại trên máy chủ',
        });
      }

      return res.download(fullPath, safeName);
    } catch (err) {
      console.error('Lỗi tải file văn bản:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi máy chủ khi tải file',
      });
    }
  }
}

module.exports = new VanBanController();