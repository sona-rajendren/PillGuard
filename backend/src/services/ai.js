// AI layer, grounded by openFDA drug labels. Two interchangeable providers:
//   1) Google Gemini  (FREE tier, no credit card)  -> set GEMINI_API_KEY
//   2) Anthropic      (paid)                       -> set ANTHROPIC_API_KEY
// If both are set, Gemini is used unless AI_PROVIDER=anthropic.
const GEMINI_KEY = () => process.env.GEMINI_API_KEY;
const ANTHROPIC_KEY = () => process.env.ANTHROPIC_API_KEY;
const provider = () => {
  const want = (process.env.AI_PROVIDER || '').toLowerCase();
  if (want === 'anthropic' && ANTHROPIC_KEY()) return 'anthropic';
  if (want === 'gemini' && GEMINI_KEY()) return 'gemini';
  if (GEMINI_KEY()) return 'gemini';
  if (ANTHROPIC_KEY()) return 'anthropic';
  return null;
};
exports.enabled = () => !!provider();
exports.provider = provider;

const DISCLAIMER = 'Informational only - not a substitute for advice from your doctor or pharmacist.';

// Pull a JSON object out of a model reply even if it adds prose or code fences.
const parseJson = (text) => {
  const t = text.replace(/```json|```/g, '').trim();
  try { return JSON.parse(t); } catch { /* fall through */ }
  const m = t.match(/\{[\s\S]*\}/);
  if (!m) throw new Error('AI returned an unreadable answer');
  return JSON.parse(m[0]);
};

// parts: [{ text } | { image: { buf, mime } }]
async function askGemini(parts, system) {
  const model = process.env.GEMINI_MODEL || 'gemini-2.5-flash';
  const generationConfig = { responseMimeType: 'application/json', maxOutputTokens: 2048, temperature: 0.2 };
  if (/2\.5-flash/.test(model)) generationConfig.thinkingConfig = { thinkingBudget: 0 }; // faster, saves free quota
  const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
    signal: AbortSignal.timeout(15000),
    method: 'POST',
    headers: { 'x-goog-api-key': GEMINI_KEY(), 'content-type': 'application/json' },
    body: JSON.stringify({
      systemInstruction: { parts: [{ text: system }] },
      contents: [{ role: 'user', parts: parts.map((p) => (p.image
        ? { inlineData: { mimeType: p.image.mime || 'image/jpeg', data: p.image.buf.toString('base64') } }
        : { text: p.text })) }],
      generationConfig,
    }),
  });
  if (!r.ok) {
    const msg = r.status === 429 ? 'AI free-tier limit reached, try again in a minute' : `AI service error ${r.status}`;
    throw Object.assign(new Error(msg), { status: r.status === 429 ? 429 : 502 });
  }
  const d = await r.json();
  const text = (d.candidates?.[0]?.content?.parts || []).map((p) => p.text || '').join('');
  if (!text) throw new Error('AI returned an empty answer (the image may have been blocked)');
  return parseJson(text);
}

async function askAnthropic(parts, system) {
  const content = parts.map((p) => (p.image
    ? { type: 'image', source: { type: 'base64', media_type: p.image.mime || 'image/jpeg', data: p.image.buf.toString('base64') } }
    : { type: 'text', text: p.text }));
  const r = await fetch('https://api.anthropic.com/v1/messages', {
    signal: AbortSignal.timeout(15000),
    method: 'POST',
    headers: { 'x-api-key': ANTHROPIC_KEY(), 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
    body: JSON.stringify({ model: process.env.ANTHROPIC_MODEL || 'claude-sonnet-5-5', max_tokens: 900, system, messages: [{ role: 'user', content }] }),
  });
  if (!r.ok) throw new Error(`AI service error ${r.status}`);
  const d = await r.json();
  return parseJson(d.content.filter((c) => c.type === 'text').map((c) => c.text).join(''));
}

const ask = (parts, system) => (provider() === 'gemini' ? askGemini(parts, system) : askAnthropic(parts, system));

// Pull the "drug_interactions" label section from openFDA (factual grounding)
async function fdaLabel(name) {
  try {
    const q = encodeURIComponent(`openfda.generic_name:"${name}" OR openfda.brand_name:"${name}"`);
    const r = await fetch(`https://api.fda.gov/drug/label.json?search=${q}&limit=1`, { signal: AbortSignal.timeout(4500) });
    if (!r.ok) return '';
    const d = await r.json();
    return (d.results?.[0]?.drug_interactions || []).join(' ').slice(0, 3000);
  } catch { return ''; }
}

exports.interactionCheck = async (existingMeds, newMed) => {
  const labels = await Promise.all([newMed, ...existingMeds].map(async (n) => ({ drug: n, label: await fdaLabel(n) })));
  const newLabel = labels[0].label.toLowerCase();

  const keywordFallback = (why) => {
    if (!newLabel) return {
      severity: 'unknown', summary: 'No interaction label text was available for this medicine.',
      details: [], source: 'openFDA (label unavailable)', disclaimer: DISCLAIMER,
    };
    const hits = existingMeds.filter((m) => newLabel.includes(m.toLowerCase()));
    return {
      severity: hits.length ? 'moderate' : 'unknown',
      summary: hits.length
        ? `The FDA label for ${newMed} mentions: ${hits.join(', ')}. Please confirm with your doctor.`
        : `No direct mention found in the FDA label for ${newMed}. This is not a guarantee of safety.`,
      details: [], source: `openFDA (keyword match${why ? `, ${why}` : ''})`, disclaimer: DISCLAIMER,
    };
  };
  if (!exports.enabled()) return keywordFallback();

  const system = 'You are a careful clinical-pharmacology assistant. Use ONLY the supplied FDA label text as evidence; ' +
    'if evidence is missing say so and use severity "unknown". Reply with JSON only: ' +
    '{"severity":"none|minor|moderate|major|unknown","summary":"<=2 plain-language sentences for an elderly patient","details":["one line per relevant clash"]}';
  try {
    const out = await ask([{ text: JSON.stringify({ existingMeds, newMed, fdaLabels: labels }) }], system);
    return { ...out, source: 'openFDA + AI explanation', disclaimer: DISCLAIMER };
  } catch (e) { // AI down or rate-limited: never break the feature
    console.warn('AI interaction check failed, using fallback:', e.message);
    return keywordFallback('AI unavailable');
  }
};

exports.identifyPill = async (buf, mime, prescribed) => {
  const system = 'You identify pills from photos. Never guess beyond what is visible. Reply JSON only: ' +
    '{"description":"color/shape/imprint","likelyDrug":"name or null","matchesPrescription":true|false|null,"confidence":"low|medium|high"}';
  const out = await ask([{ image: { buf, mime } }, { text: `Prescribed drugs: ${prescribed.join(', ') || 'none listed'}. Identify the pill.` }], system);
  return { ...out, disclaimer: DISCLAIMER };
};

exports.verifyBlister = async (buf, mime, drugName) => {
  const system = 'You verify medication blister-pack photos. Reply JSON only: {"verified":true|false,"note":"short reason"}. ' +
    'verified=true only if a blister pack is clearly visible and at least one tablet slot looks emptied.';
  return ask([{ image: { buf, mime } }, { text: `Expected medication: ${drugName}` }], system);
};
