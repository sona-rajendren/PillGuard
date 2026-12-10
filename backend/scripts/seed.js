// Demo data: doctor, patient, caregiver + 14 days of history. Password for all: password123
//   npm run seed             -> only loads into an EMPTY database
//   npm run seed -- --reset  -> wipes PillGuard collections first, then loads demo data
require('../src/config/env');
const bcrypt = require('bcryptjs');
const mongoose = require('mongoose');
const User = require('../src/models/User');
const PatientProfile = require('../src/models/PatientProfile');
const Prescription = require('../src/models/Prescription');
const DoseLog = require('../src/models/DoseLog');
const Vital = require('../src/models/Vital');
const Alert = require('../src/models/Alert');
const AiCheck = require('../src/models/AiCheck');

(async () => {
  if (!process.env.MONGO_URI) throw new Error('MONGO_URI is not set. Run "npm run setup:env" first.');
  await mongoose.connect(process.env.MONGO_URI, { serverSelectionTimeoutMS: 8000 });

  const collections = [User, PatientProfile, Prescription, DoseLog, Vital, Alert, AiCheck];
  if (process.argv.includes('--reset')) {
    await Promise.all(collections.map((model) => model.deleteMany({})));
    console.log('Existing PillGuard data removed.');
  } else if ((await Promise.all(collections.map((model) => model.exists({})))).some(Boolean)) {
    console.log('Database already contains records - nothing changed.');
    console.log('To wipe it and reload the demo data, run:  npm run seed -- --reset');
    return;
  }

  const passwordHash = await bcrypt.hash('password123', 10);
  const [doc, pat, care] = await User.create([
    { name: 'Dr. Meera Rao', email: 'doctor@demo.com', role: 'doctor', passwordHash },
    { name: 'Ramesh Kumar', email: 'patient@demo.com', role: 'patient', passwordHash },
    { name: 'Anita Kumar', email: 'caregiver@demo.com', role: 'caregiver', passwordHash },
  ]);
  await PatientProfile.create({ userId: pat._id, age: 68, conditions: ['Type 2 Diabetes', 'Hypertension'], doctorId: doc._id, caregiverIds: [care._id] });
  const rx = await Prescription.create({
    patientId: pat._id, doctorId: doc._id, startDate: new Date(Date.now() - 20 * 86400000),
    drugs: [
      { name: 'Metformin', dose: '500 mg', times: ['08:00', '20:00'], frequency: 'Twice daily', purpose: 'Blood sugar control', instructions: 'Take after meals', form: 'tablet', color: 'White', shape: 'Round', totalPills: 60, pillsRemaining: 42 },
      { name: 'Amlodipine', dose: '5 mg', times: ['09:00'], frequency: 'Daily', purpose: 'Blood pressure', form: 'tablet', color: 'White', shape: 'Round', totalPills: 30, pillsRemaining: 21 },
    ],
  });

  const logs = [];
  for (let d = 14; d >= 1; d--) {
    for (const [name, dose, hour] of [['Metformin', '500 mg', 8], ['Metformin', '500 mg', 20], ['Amlodipine', '5 mg', 9]]) {
      const at = new Date(); at.setDate(at.getDate() - d); at.setHours(hour, 0, 0, 0);
      const taken = Math.random() < 0.8;
      logs.push({ patientId: pat._id, prescriptionId: rx._id, drugName: name, dose, scheduledAt: at, status: taken ? 'taken' : 'missed', takenAt: taken ? at : undefined });
    }
  }
  await DoseLog.insertMany(logs);

  const vitals = [];
  for (let d = 14; d >= 0; d--) {
    const at = new Date(Date.now() - d * 86400000);
    vitals.push({ patientId: pat._id, type: 'glucose', value: 110 + Math.round(Math.random() * 90), recordedAt: at });
    vitals.push({ patientId: pat._id, type: 'bp', systolic: 120 + Math.round(Math.random() * 45), diastolic: 78 + Math.round(Math.random() * 25), recordedAt: at });
  }
  await Vital.insertMany(vitals);
  console.log('Seeded. Logins: doctor@demo.com / patient@demo.com / caregiver@demo.com  (password: password123)');
})()
  .catch((error) => { console.error('Seed failed:', error.message); process.exitCode = 1; })
  .finally(() => mongoose.disconnect());
