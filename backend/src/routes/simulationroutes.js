const express = require('express');
const router = express.Router();
const simulationController = require('../controllers/simulationcontroller');

router.get('/sinh-vien/:maSinhVien', (req, res) =>
  simulationController.getSimulationContext(req, res)
);

router.get('/lich-su/:maSinhVien', (req, res) =>
  simulationController.getSimulationHistory(req, res)
);

router.post('/lich-su', (req, res) =>
  simulationController.saveSimulationHistory(req, res)
);

router.delete('/lich-su/:id', (req, res) =>
  simulationController.deleteSimulationHistory(req, res)
);

module.exports = router;