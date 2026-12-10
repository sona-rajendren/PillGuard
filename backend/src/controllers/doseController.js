const fs = require('node:fs/promises');
const path = require('node:path');
const { UPLOAD_DIR } = require('../config/paths');
const { randomUUID } = require('node:crypto');
const DoseLog = require('../models/DoseLog');
const ai = require('../services/ai');
const AiCheck = require('../models/AiCheck');
const { generateForPatient, dayStart, adherence } = require('../services/doseService');

exports.today = async (req, res) => {
  await generateForPatient(req.patientId);
  const start = dayStart();
  const end = new Date(start);
  end.setDate(end.getDate() + 1);
  res.json(await DoseLog.find({ patientId: req.patientId, scheduledAt: { $gte: start, $lt: end } }).sort('scheduledAt'));
};

async function available(req, res, statuses) {
  const dose = await DoseLog.findById(req.params.id);
  if (!dose) { res.status(404).json({ message: 'Dose not found' }); return null; }
  if (String(dose.patientId) !== String(req.user._id)) { res.status(403).json({ message: 'Not your dose' }); return null; }
  if (!statuses.includes(dose.status)) { res.status(409).json({ message: 'Dose already recorded' }); return null; }
  return dose;
}

exports.confirm = async (req, res) => {
  const allowed = ['pending', 'missed'];
  const dose = await available(req, res, allowed);
  if (!dose) return;
  const changes = { status: 'taken', takenAt: new Date() };
  let photoPath;
  if (req.file) {
    const extensions = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp' };
    const extension = extensions[req.file.mimetype];
    if (!extension) return res.status(422).json({ message: 'Upload a JPEG, PNG or WebP photo' });
    const name = randomUUID() + '.' + extension;
    photoPath = path.join(UPLOAD_DIR, name);
    await fs.writeFile(photoPath, req.file.buffer, { flag: 'wx' });
    changes.photoUrl = '/uploads/' + name;
    if (ai.enabled()) {
      try {
        const check = await ai.verifyBlister(req.file.buffer, req.file.mimetype, dose.drugName);
        changes.aiVerified = check.verified === true;
        changes.aiNote = check.note;
      } catch { changes.aiNote = 'Image review unavailable'; }
    }
  }
  let saved;
  try {
    saved = await DoseLog.findOneAndUpdate({ _id: dose._id, patientId: req.user._id, status: { $in: allowed } },
      { $set: changes }, { new: true });
  } finally {
    if (!saved && photoPath) await fs.unlink(photoPath).catch(() => {});
  }
  if (!saved) return res.status(409).json({ message: 'The dose was already updated. Refresh the schedule.' });
  if (typeof changes.aiVerified === 'boolean') {
    await AiCheck.create({ userId: req.user._id, kind: 'blister', input: { dose: dose._id }, result: { verified: changes.aiVerified, note: changes.aiNote } }).catch(() => {});
  }
  res.json(saved);
};

exports.skip = async (req, res) => {
  const dose = await available(req, res, ['pending']);
  if (!dose) return;
  const saved = await DoseLog.findOneAndUpdate({ _id: dose._id, status: 'pending' }, { status: 'skipped' }, { new: true });
  if (!saved) return res.status(409).json({ message: 'The dose was already updated. Refresh the schedule.' });
  res.json(saved);
};

exports.adherence = async (req, res) => {
  const days = parseInt(req.query.range, 10) || 30;
  res.json(await adherence(req.patientId, Math.max(1, Math.min(days, 90))));
};
