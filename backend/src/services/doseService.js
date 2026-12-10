const Prescription = require('../models/Prescription');
const DoseLog = require('../models/DoseLog');

const dayStart = (value = new Date()) => {
  const date = new Date(value);
  date.setHours(0, 0, 0, 0);
  return date;
};
exports.dayStart = dayStart;

function plusDays(date, offset) {
  const next = new Date(date);
  next.setDate(next.getDate() + offset);
  return next;
}
function key(date) {
  return [date.getFullYear(), String(date.getMonth() + 1).padStart(2, '0'), String(date.getDate()).padStart(2, '0')].join('-');
}

exports.generateForPatient = async (patientId, day = new Date()) => {
  const start = dayStart(day);
  const end = plusDays(start, 1);
  const rxs = await Prescription.find({ patientId, status: 'active', startDate: { $lt: end },
    $or: [{ endDate: null }, { endDate: { $gte: new Date(key(start) + 'T00:00:00Z') } }] });
  for (const rx of rxs) {
    for (const drug of rx.drugs) {
      for (const time of drug.times) {
        const [hours, minutes] = time.split(':').map(Number);
        const at = new Date(start);
        at.setHours(hours, minutes);
        if (at < rx.startDate) continue;
        try {
          await DoseLog.updateOne({ patientId, prescriptionId: rx._id, drugName: drug.name, scheduledAt: at },
            { $setOnInsert: { status: 'pending', dose: drug.dose } }, { upsert: true });
        } catch (e) { if (e.code !== 11000) throw e; }
      }
    }
  }
};

exports.adherence = async (patientId, days = 30) => {
  const today = dayStart();
  const from = plusDays(today, 1 - days);
  const logs = await DoseLog.find({ patientId, scheduledAt: { $gte: from, $lt: plusDays(today, 1) }, status: { $ne: 'pending' } });
  const rows = new Map();
  for (let i = 0; i < days; i++) {
    const date = key(plusDays(from, i));
    rows.set(date, { date, taken: 0, missed: 0, skipped: 0 });
  }
  for (const log of logs) rows.get(key(log.scheduledAt))[log.status]++;
  const values = [...rows.values()];
  const total = values.reduce((n, d) => n + d.taken + d.missed + d.skipped, 0);
  const taken = values.reduce((n, d) => n + d.taken, 0);
  return { days: values, percent: total ? Math.round(100 * taken / total) : null };
};
