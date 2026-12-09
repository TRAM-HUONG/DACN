const express = require('express');
const router = express.Router();
const phuHuynhController = require('../controllers/phuhuynhcontroller');

router.get('/:maPhuHuynh/dashboard', phuHuynhController.getDashboard);
router.post(
  '/:maPhuHuynh/canh-bao/:maCanhBao/phan-hoi',
  phuHuynhController.replyWarning
);
router.post(
  '/:maPhuHuynh/thong-bao/:maThongBao/phan-hoi',
  phuHuynhController.replyNotice
);

module.exports = router;