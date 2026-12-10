import { useCallback, useEffect, useRef, useState } from 'react';
import api, { errMsg } from '../api';

const time = (d) => new Date(d).toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
const icon = { taken: '✅', missed: '❌', skipped: '⏭', pending: '⏰' };

// Patient-only: today's doses with confirm (optional blister photo) / skip.
export default function PatientToday({ onChange }) {
  const [doses, setDoses] = useState([]);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState('');
  const fileRef = useRef(null);
  const target = useRef(null);

  const load = useCallback(async () => {
    try { setDoses((await api.get('/doses/today')).data); setErr(''); } catch (e) { setErr(errMsg(e)); }
  }, []);
  useEffect(() => { load(); const t = setInterval(load, 30000); return () => clearInterval(t); }, [load]);

  const done = () => { load(); onChange?.(); };
  const confirm = async (d, file) => {
    setBusy(d._id);
    try {
      const body = new FormData();
      if (file) body.append('photo', file);
      await api.post(`/doses/${d._id}/confirm`, body, { headers: { 'Content-Type': 'multipart/form-data' } });
      done();
    } catch (e) { setErr(errMsg(e)); } finally { setBusy(''); }
  };
  const skip = async (d) => {
    setBusy(d._id);
    try { await api.post(`/doses/${d._id}/skip`); done(); } catch (e) { setErr(errMsg(e)); } finally { setBusy(''); }
  };

  return <div className="card">
    <h3>Today's doses</h3>
    {err && <div className="error" onClick={() => setErr('')}>{err}</div>}
    {!doses.length && !err && <p className="muted">No doses scheduled today. Your doctor will add prescriptions.</p>}
    {doses.map((d) => <div key={d._id} className="rx">
      <div>
        <b>{icon[d.status]} {d.drugName}</b> {d.dose} <span className="muted small">· {time(d.scheduledAt)} · {d.status}{d.aiVerified ? ' · AI verified' : ''}</span>
        {d.aiNote && <div className="muted small">{d.aiNote}</div>}
      </div>
      {(d.status === 'pending' || d.status === 'missed') && <div className="row wrap">
        <button className="btn small" disabled={busy === d._id} onClick={() => confirm(d)}>Taken</button>
        <button className="btn small ghost" disabled={busy === d._id} onClick={() => { target.current = d; fileRef.current?.click(); }}>Taken + photo</button>
        {d.status === 'pending' && <button className="btn small ghost" disabled={busy === d._id} onClick={() => skip(d)}>Skip</button>}
      </div>}
    </div>)}
    <input ref={fileRef} hidden type="file" accept="image/*" capture="environment"
      onChange={(e) => { const f = e.target.files?.[0]; const d = target.current; e.target.value = ''; if (f && d) confirm(d, f); }} />
  </div>;
}
