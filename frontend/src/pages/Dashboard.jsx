import { useCallback, useEffect, useState } from 'react';
import { Link, Navigate } from 'react-router-dom';
import api from '../api';
import { useAuth } from '../auth';
import PillScanner from '../components/PillScanner';

export default function Dashboard() {
  const { user } = useAuth();
  const [patients, setPatients] = useState([]);
  const [alerts, setAlerts] = useState([]);
  const load = useCallback(async () => {
    const [p, a] = await Promise.all([api.get('/patients'), api.get('/alerts?acknowledged=false')]);
    setPatients(p.data); setAlerts(a.data);
  }, []);
  useEffect(() => { if (user.role === 'patient') return; load(); const t = setInterval(load, 15000); return () => clearInterval(t); }, [load, user.role]);

  if (user.role === 'patient') return <Navigate to={`/patients/${user._id}`} replace />;
  const ack = async (id) => { await api.put(`/alerts/${id}/ack`); load(); };
  const color = (p) => (p == null ? 'grey' : p >= 85 ? 'green' : p >= 60 ? 'amber' : 'red');

  return (
    <div className="dashboard-shell">
      <div className="welcome-row">
        <div><span className="eyebrow">CARE COMMAND CENTER</span><h1>Good day, {user.name.split(' ')[0]}</h1><p className="muted">A clearer view of the people and routines in your care.</p></div>
        <div className="live-chip"><span className="live-dot"/> LIVE MONITORING</div>
      </div>
      <div className="stat-strip">
        <div className="stat-card"><span>CONNECTED PATIENTS</span><strong>{patients.length.toString().padStart(2,'0')}</strong><small>Across your care circle</small></div>
        <div className="stat-card"><span>OPEN SAFETY ALERTS</span><strong className={alerts.length ? 'stat-hot' : ''}>{alerts.length.toString().padStart(2,'0')}</strong><small>{alerts.length ? 'Needs a review' : 'No action needed'}</small></div>
        <div className="stat-card accent-stat"><span>CARE PULSE</span><strong>{alerts.some(a => a.severity === 'critical') ? 'ATTEND' : alerts.length ? 'REVIEW' : 'STEADY'}</strong><small>Based on current signals</small></div>
      </div>
      <PillScanner patients={patients} />
      <div className="grid2">
      <section>
        <div className="section-heading"><div><span className="eyebrow">YOUR CARE CIRCLE</span><h2>Patients</h2></div><span className="count-badge">{patients.length} linked</span></div>
        {!patients.length && <p className="muted">No patients linked yet. Patients can register with your email as their doctor.</p>}
        <div className="cards">
          {patients.map((p) => (
            <Link key={p._id} to={`/patients/${p._id}`} className="card patient">
              <b>{p.name}</b>
              <span className="muted small">{p.profile.age ? `${p.profile.age} yrs · ` : ''}{p.profile.conditions.join(', ')}</span>
              <div className="row">
                <span className={`pill ${color(p.adherence)}`}>{p.adherence == null ? 'No data' : `${p.adherence}% adherence (7d)`}</span>
                {p.openAlerts > 0 && <span className="pill red">{p.openAlerts} alert{p.openAlerts > 1 ? 's' : ''}</span>}
              </div>
            </Link>
          ))}
        </div>
      </section>
      <section>
        <div className="section-heading"><div><span className="eyebrow">ATTENTION QUEUE</span><h2>Safety alerts</h2></div></div>
        {!alerts.length && <div className="clear-state"><span>✓</span><b>All clear for now</b><small>New safety signals appear here.</small></div>}
        {alerts.map((a) => (
          <div key={a._id} className={`card alert ${a.severity}`}>
            <div><b>{a.type.replace('_', ' ')}</b> · <span className="muted small">{new Date(a.createdAt).toLocaleString()}</span></div>
            <div>{a.message}</div>
            <button className="btn small" onClick={() => ack(a._id)}>Acknowledge</button>
          </div>
        ))}
      </section>
      </div>
    </div>
  );
}
