import { useRef, useState } from 'react';
import api, { errMsg } from '../api';

export default function PillScanner({ patients = [] }) {
  const input = useRef(null);
  const [patientId, setPatientId] = useState(patients[0]?._id || '');
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState(null);
  const [error, setError] = useState('');

  const scan = async (file) => {
    if (!file) return;
    setBusy(true); setError(''); setResult(null);
    try {
      const body = new FormData(); body.append('image', file);
      if (patientId) body.append('patientId', patientId);
      const { data } = await api.post('/ai/identify-pill', body, { headers: { 'Content-Type': 'multipart/form-data' } });
      setResult(data);
    } catch (e) { setError(errMsg(e)); }
    finally { setBusy(false); if (input.current) input.current.value = ''; }
  };

  return <section className="scanner-panel">
    <div className="scanner-copy"><span className="eyebrow">PILLGUARD VISION · SAFETY ASSIST</span><h2>Scan before you take.</h2><p>Capture a clear photo of a pill or its packaging. PillGuard compares the image with active prescriptions and flags anything that needs a second look.</p>
      <div className="scan-steps"><span><i>01</i> Capture</span><span><i>02</i> Compare</span><span><i>03</i> Review</span></div>
      {patients.length > 0 && <label className="scan-select">Scanning for<select value={patientId} onChange={e => setPatientId(e.target.value)}>{patients.map(p => <option key={p._id} value={p._id}>{p.name}</option>)}</select></label>}
      <button className="scan-button" disabled={busy || (patients.length > 0 && !patientId)} onClick={() => input.current?.click()}><span>{busy ? '◌' : '⌕'}</span>{busy ? 'Analyzing image…' : 'Open pill scanner'}<b>↗</b></button>
      <input ref={input} hidden type="file" accept="image/*" capture="environment" onChange={e => scan(e.target.files?.[0])}/>
    </div>
    <div className="scanner-visual"><div className="scan-orbit orbit-one"/><div className="scan-orbit orbit-two"/><div className="scan-target"><span className="corner c1"/><span className="corner c2"/><span className="corner c3"/><span className="corner c4"/><div className="capsule">✦</div><div className="scan-line"/></div><div className="scan-label"><span className="live-dot"/> SECURE IMAGE ANALYSIS</div>
    </div>
    {(error || result) && <div className={`scan-result ${error ? 'scan-error' : `scan-${result?.severity || 'unknown'}`}`}>
      {error ? <><b>Scanner unavailable</b><span>{error}</span></> : <><b>{result.likelyDrug || 'Image reviewed'} · {result.confidence || 'Confidence unavailable'}</b><span>{result.description || result.summary || 'Review the medication packaging and confirm with a pharmacist.'}</span>{result.matchesPrescription === true && <em>Matches an active prescription</em>}{result.matchesPrescription === false && <em>Does not match an active prescription — pause and verify</em>}{result.disclaimer && <small>{result.disclaimer}</small>}</>}
    </div>}
  </section>;
}
