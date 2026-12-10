import { useState } from 'react';
import api, { errMsg } from '../api';

// Patient-only: log glucose or blood pressure. Out-of-range readings alert the care team.
export default function VitalsForm({ onSaved }) {
  const [type, setType] = useState('glucose');
  const [f, setF] = useState({ value: '', systolic: '', diastolic: '' });
  const [msg, setMsg] = useState(''), [err, setErr] = useState('');
  const set = (k) => (e) => setF({ ...f, [k]: e.target.value });

  const save = async (e) => {
    e.preventDefault(); setErr(''); setMsg('');
    try {
      const body = type === 'glucose' ? { type, value: Number(f.value) } : { type, systolic: Number(f.systolic), diastolic: Number(f.diastolic) };
      const { data } = await api.post('/vitals', body);
      setF({ value: '', systolic: '', diastolic: '' });
      setMsg(data.alert ? '⚠ Out of range — your care team has been alerted' : 'Reading saved');
      onSaved?.();
    } catch (e) { setErr(errMsg(e)); }
  };

  return <form className="card" onSubmit={save}>
    <h3>Log a reading</h3>
    <div className="row">
      <button type="button" className={`btn small ${type === 'glucose' ? '' : 'ghost'}`} onClick={() => setType('glucose')}>Glucose</button>
      <button type="button" className={`btn small ${type === 'bp' ? '' : 'ghost'}`} onClick={() => setType('bp')}>Blood pressure</button>
    </div>
    {type === 'glucose'
      ? <input type="number" placeholder="Glucose (mg/dL)" value={f.value} onChange={set('value')} required />
      : <div className="row"><input type="number" placeholder="Systolic" value={f.systolic} onChange={set('systolic')} required />
          <input type="number" placeholder="Diastolic" value={f.diastolic} onChange={set('diastolic')} required /></div>}
    {err && <div className="error">{err}</div>}
    {msg && <div className="ok">{msg}</div>}
    <button className="btn">Save reading</button>
  </form>;
}
