const r = require('express').Router();
const { body } = require('express-validator');
const validate = require('../middleware/validate');
const { protect, allow } = require('../middleware/auth');
const { patientScope } = require('../middleware/access');
const c = require('../controllers/prescriptionController');

const drugRules = [
  body('drugs').isArray({ min: 1 }).withMessage('At least one drug is required'),
  body('drugs.*.name').trim().notEmpty().withMessage('Drug name required'),
  body('endDate').optional({ nullable: true }).isISO8601({ strict: true }).withMessage('End date must be a valid date'),
  body('drugs.*.times').isArray({ min: 1 }).withMessage('At least one dose time required'),
  body('drugs.*.times.*').matches(/^([01]\d|2[0-3]):[0-5]\d$/).withMessage('Times must be HH:MM (24h)'),
  body('drugs.*.frequency').optional().trim(),
  body('drugs.*.purpose').optional().trim(),
  body('drugs.*.instructions').optional().trim(),
  body('drugs.*.form').optional().trim(),
  body('drugs.*.color').optional().trim(),
  body('drugs.*.shape').optional().trim(),
  body('drugs.*.totalPills').optional().isNumeric(),
  body('drugs.*.pillsRemaining').optional().isNumeric(),
];
r.use(protect);
r.get('/', patientScope, c.list);
r.post('/', allow('doctor'), body('patientId').notEmpty().withMessage('patientId required'), drugRules, validate, patientScope, c.create);
r.put('/:id', allow('doctor'), body('status').optional().isIn(['active', 'completed', 'cancelled']),
  async (req, res, next) => {
    if (req.body.drugs !== undefined) await Promise.all(drugRules.map((rule) => rule.run(req)));
    else if (req.body.endDate != null) await body('endDate').isISO8601({ strict: true }).run(req);
    next();
  }, validate, c.update);
r.delete('/:id', allow('doctor'), c.remove);
module.exports = r;
