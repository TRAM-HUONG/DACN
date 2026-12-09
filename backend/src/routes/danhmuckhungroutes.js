const express = require('express');
const router = express.Router();
const repo = require('../repositories/danhmuckhungrepository');

let controller = null;
try {
  controller = require('../controllers/danhmuckhungcontroller');
} catch (_) {
  controller = null;
}

router.get('/overview', async (req, res, next) => {
  try {
    if (controller && typeof controller.overview === 'function') {
      return await controller.overview(req, res, next);
    }
    const { maNganh = '', maKhoa = '', search = '' } = req.query;
    const data = await repo.getOverview({ maNganh, maKhoa, search });
    return res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
});

router.post('/khoa', async (req, res, next) => {
  try {
    if (controller && typeof controller.saveDepartment === 'function') {
      return await controller.saveDepartment(req, res, next);
    }
    const result = await repo.saveDepartment(req.body);
    return res
      .status(result.status)
      .json({ success: result.ok, message: result.message });
  } catch (err) {
    next(err);
  }
});

router.delete('/khoa/:maKhoa', async (req, res, next) => {
  try {
    if (controller && typeof controller.deleteDepartment === 'function') {
      return await controller.deleteDepartment(req, res, next);
    }
    const result = await repo.deleteDepartment(req.params.maKhoa);
    return res
      .status(result.status)
      .json({ success: result.ok, message: result.message });
  } catch (err) {
    next(err);
  }
});

const handleSaveMajor = async (req, res, next) => {
  try {
    const result = await repo.saveMajor(req.body);
    return res
      .status(result.status)
      .json({ success: result.ok, message: result.message });
  } catch (err) {
    next(err);
  }
};

const handleDeleteMajor = async (req, res, next) => {
  try {
    const result = await repo.deleteMajor(req.params.maNganh);
    return res
      .status(result.status)
      .json({ success: result.ok, message: result.message });
  } catch (err) {
    next(err);
  }
};

router.post('/nganh-hoc', handleSaveMajor);
router.post('/nganh', handleSaveMajor);
router.delete('/nganh-hoc/:maNganh', handleDeleteMajor);
router.delete('/nganh/:maNganh', handleDeleteMajor);

router.post('/mon-hoc', async (req, res, next) => {
  try {
    if (controller && typeof controller.saveSubject === 'function') {
      return await controller.saveSubject(req, res, next);
    }
    const result = await repo.saveSubject(req.body);
    return res
      .status(result.status)
      .json({ success: result.ok, message: result.message });
  } catch (err) {
    next(err);
  }
});

router.delete('/mon-hoc/:maMonHoc', async (req, res, next) => {
  try {
    if (controller && typeof controller.deleteSubject === 'function') {
      return await controller.deleteSubject(req, res, next);
    }
    const result = await repo.deleteSubject(req.params.maMonHoc);
    return res
      .status(result.status)
      .json({ success: result.ok, message: result.message });
  } catch (err) {
    next(err);
  }
});

router.post('/khung-chuong-trinh', async (req, res, next) => {
  try {
    if (controller && typeof controller.saveCurriculumItem === 'function') {
      return await controller.saveCurriculumItem(req, res, next);
    }
    const result = await repo.saveCurriculumItem(req.body);
    return res
      .status(result.status)
      .json({ success: result.ok, message: result.message });
  } catch (err) {
    next(err);
  }
});

router.delete(
  '/khung-chuong-trinh/:maChuongTrinhKhung',
  async (req, res, next) => {
    try {
      if (controller && typeof controller.deleteCurriculumItem === 'function') {
        return await controller.deleteCurriculumItem(req, res, next);
      }
      const result = await repo.deleteCurriculumItem(
        req.params.maChuongTrinhKhung
      );
      return res
        .status(result.status)
        .json({ success: result.ok, message: result.message });
    } catch (err) {
      next(err);
    }
  }
);

module.exports = router;