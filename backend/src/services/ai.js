/**
 * PILLGUARD - AI SERVICE
 *
 * AI Providers:
 * 1. Google Gemini
 * 2. Anthropic Claude (optional)
 *
 * Features:
 * - Medicine image identification
 * - Prescription comparison
 * - Blister pack verification
 * - Drug interaction checking using openFDA
 * - Automatic retries for temporary AI errors
 */

const GEMINI_KEY = () => process.env.GEMINI_API_KEY;
const ANTHROPIC_KEY = () => process.env.ANTHROPIC_API_KEY;

const DISCLAIMER =
  'Informational only. Not a substitute for advice from your doctor or pharmacist.';

// ==================================================
// 1. PROVIDER SELECTION
// ==================================================

const provider = () => {
  const selected = (process.env.AI_PROVIDER || 'gemini')
    .trim()
    .toLowerCase();

  if (selected === 'gemini' && GEMINI_KEY()) return 'gemini';

  if (selected === 'anthropic' && ANTHROPIC_KEY()) {
    return 'anthropic';
  }

  if (GEMINI_KEY()) return 'gemini';
  if (ANTHROPIC_KEY()) return 'anthropic';

  return null;
};

exports.provider = provider;
exports.enabled = () => Boolean(provider());

// ==================================================
// 2. JSON PARSER
// ==================================================

function parseJson(text) {
  if (!text || typeof text !== 'string') {
    throw new Error('AI returned an empty response');
  }

  const cleaned = text
    .replace(/```json/gi, '')
    .replace(/```/g, '')
    .trim();

  try {
    return JSON.parse(cleaned);
  } catch {
    const start = cleaned.indexOf('{');
    const end = cleaned.lastIndexOf('}');

    if (start === -1 || end === -1 || end < start) {
      throw new Error('AI returned invalid JSON');
    }

    return JSON.parse(cleaned.slice(start, end + 1));
  }
}

// ==================================================
// 3. IMAGE VALIDATION
// ==================================================

function validateImage(buf, mime) {
  if (!Buffer.isBuffer(buf) || buf.length === 0) {
    throw new Error('Invalid or empty image');
  }

  const allowed = [
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/heic',
    'image/heif'
  ];

  const contentType = (mime || 'image/jpeg')
    .split(';')[0]
    .trim()
    .toLowerCase();

  if (!allowed.includes(contentType)) {
    throw new Error('Unsupported image format: ' + contentType);
  }

  if (buf.length > 15 * 1024 * 1024) {
    throw new Error('Image must be smaller than 15 MB');
  }

  return contentType;
}

// ==================================================
// 4. GEMINI API WITH AUTOMATIC RETRIES
// ==================================================

async function askGemini(parts, system) {
  const apiKey = GEMINI_KEY();

  if (!apiKey) {
    throw new Error('GEMINI_API_KEY is missing from backend .env');
  }

  const model = (
    process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite'
  ).trim();

  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

  const requestParts = parts.map((part) => {
    if (part.image) {
      return {
        inlineData: {
          mimeType: part.image.mime,
          data: part.image.buf.toString('base64')
        }
      };
    }

    return {
      text: part.text
    };
  });

  const body = {
    systemInstruction: {
      parts: [{ text: system }]
    },

    contents: [{
      role: 'user',
      parts: requestParts
    }],

    generationConfig: {
      responseMimeType: 'application/json',
      temperature: 0.2,
      maxOutputTokens: 2048
    }
  };

  let response;
  let data;

  const retryableStatuses = [429, 500, 502, 503, 504];

  // Maximum 3 attempts.
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      response = await fetch(url, {
        method: 'POST',

        signal: AbortSignal.timeout(30000),

        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey
        },

        body: JSON.stringify(body)
      });

    } catch (error) {
      if (attempt === 2) {
        throw new Error(
          `Gemini network error: ${error.message}`
        );
      }

      const delay = 2000 * Math.pow(2, attempt);

      console.warn(
        `Gemini network error. Retrying in ${delay / 1000} seconds.`
      );

      await new Promise(resolve => setTimeout(resolve, delay));
      continue;
    }

    const responseText = await response.text();

    try {
      data = JSON.parse(responseText);
    } catch {
      throw new Error(
        `Gemini returned invalid JSON. HTTP ${response.status}`
      );
    }

    if (response.ok) {
      break;
    }

    const googleMessage =
      data.error?.message || 'Unknown Gemini API error';

    console.error('GEMINI API ERROR:', {
      status: response.status,
      model,
      message: googleMessage,
      attempt: attempt + 1
    });

    if (
      !retryableStatuses.includes(response.status) ||
      attempt === 2
    ) {
      const error = new Error(
        `Gemini HTTP ${response.status}: ${googleMessage}`
      );

      error.status = response.status;
      throw error;
    }

    // Exponential backoff: 2, 4 seconds.
    const delay = 2000 * Math.pow(2, attempt);

    console.log(
      `Gemini temporarily unavailable. Retry ${attempt + 1}/2 in ${delay / 1000} seconds.`
    );

    await new Promise(resolve => setTimeout(resolve, delay));
  }

  if (!response || !response.ok) {
    throw new Error('Gemini request failed after retries');
  }

  const candidate = data.candidates?.[0];

  if (!candidate) {
    throw new Error(
      'Gemini returned no candidates. Check image and safety filters.'
    );
  }

  const output = (candidate.content?.parts || [])
    .map(part => part.text || '')
    .join('')
    .trim();

  if (!output) {
    throw new Error(
      `Gemini returned no text. Finish reason: ${candidate.finishReason || 'unknown'}`
    );
  }

  return parseJson(output);
}

// ==================================================
// 5. ANTHROPIC API (OPTIONAL)
// ==================================================

async function askAnthropic(parts, system) {
  const apiKey = ANTHROPIC_KEY();

  if (!apiKey) {
    throw new Error('ANTHROPIC_API_KEY is missing');
  }

  const content = parts.map(part => {
    if (part.image) {
      return {
        type: 'image',
        source: {
          type: 'base64',
          media_type: part.image.mime,
          data: part.image.buf.toString('base64')
        }
      };
    }

    return {
      type: 'text',
      text: part.text
    };
  });

  const response = await fetch(
    'https://api.anthropic.com/v1/messages',
    {
      method: 'POST',
      signal: AbortSignal.timeout(30000),

      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json'
      },

      body: JSON.stringify({
        model: process.env.ANTHROPIC_MODEL || 'claude-sonnet-5-5',
        max_tokens: 2048,
        system,

        messages: [{
          role: 'user',
          content
        }]
      })
    }
  );

  const responseText = await response.text();

  let data;

  try {
    data = JSON.parse(responseText);
  } catch {
    throw new Error('Anthropic returned invalid JSON');
  }

  if (!response.ok) {
    const message =
      data.error?.message || 'Unknown Anthropic API error';

    throw new Error(
      `Anthropic HTTP ${response.status}: ${message}`
    );
  }

  const output = (data.content || [])
    .filter(item => item.type === 'text')
    .map(item => item.text)
    .join('');

  return parseJson(output);
}

// ==================================================
// 6. COMMON AI FUNCTION
// ==================================================

async function ask(parts, system) {
  const selectedProvider = provider();

  if (!selectedProvider) {
    throw new Error(
      'No AI provider configured. Check backend .env'
    );
  }

  if (selectedProvider === 'gemini') {
    return askGemini(parts, system);
  }

  if (selectedProvider === 'anthropic') {
    return askAnthropic(parts, system);
  }

  throw new Error('Unsupported AI provider');
}

// ==================================================
// 7. OPENFDA DRUG LABEL LOOKUP
// ==================================================

async function fdaLabel(name) {
  try {
    const safeName = String(name)
      .replace(/["\\]/g, ' ')
      .trim();

    if (!safeName) return '';

    const query = encodeURIComponent(
      `openfda.generic_name:"${safeName}" OR openfda.brand_name:"${safeName}"`
    );

    const response = await fetch(
      `https://api.fda.gov/drug/label.json?search=${query}&limit=1`,
      {
        signal: AbortSignal.timeout(5000)
      }
    );

    if (!response.ok) return '';

    const data = await response.json();

    return (
      data.results?.[0]?.drug_interactions || []
    ).join(' ').slice(0, 3000);

  } catch (error) {
    console.warn('FDA lookup failed:', error.message);
    return '';
  }
}

// ==================================================
// 8. DRUG INTERACTION CHECK
// ==================================================

exports.interactionCheck = async (existingMeds, newMed) => {
  const medications = Array.isArray(existingMeds)
    ? existingMeds
    : [];

  const labels = await Promise.all(
    [newMed, ...medications].map(async name => ({
      drug: name,
      label: await fdaLabel(name)
    }))
  );

  const newLabel = (
    labels[0]?.label || ''
  ).toLowerCase();

  const fallback = () => {
    if (!newLabel) {
      return {
        severity: 'unknown',
        summary: 'No interaction label information was available.',
        details: [],
        source: 'openFDA (label unavailable)',
        disclaimer: DISCLAIMER
      };
    }

    const hits = medications.filter(med =>
      newLabel.includes(String(med).toLowerCase())
    );

    return {
      severity: hits.length ? 'moderate' : 'unknown',

      summary: hits.length
        ? `The FDA label mentions ${hits.join(', ')}. Please confirm with your doctor or pharmacist.`
        : 'No direct mention was found in the retrieved FDA label. This does not guarantee safety.',

      details: [],
      source: 'openFDA keyword check',
      disclaimer: DISCLAIMER
    };
  };

  if (!exports.enabled()) return fallback();

  const system =
    'You are a careful clinical pharmacology assistant. ' +
    'Use only the supplied FDA label information. ' +
    'Never invent drug interactions. If evidence is insufficient, ' +
    'return severity unknown. Never claim a medicine is safe ' +
    'because an interaction was not found. Return JSON only: ' +
    '{"severity":"none|minor|moderate|major|unknown",' +
    '"summary":"plain-language explanation",' +
    '"details":["relevant interaction details"]}';

  try {
    const result = await ask(
      [{
        text: JSON.stringify({
          existingMeds: medications,
          newMed,
          fdaLabels: labels
        })
      }],
      system
    );

    return {
      ...result,
      source: 'openFDA + AI explanation',
      disclaimer: DISCLAIMER
    };

  } catch (error) {
    console.warn(
      'Interaction AI failed:',
      error.message
    );

    return fallback();
  }
};

// ==================================================
// 9. PILL IDENTIFICATION
// ==================================================

exports.identifyPill = async (
  buf,
  mime,
  prescribed = []
) => {
  const contentType = validateImage(buf, mime);

  const system =
    'You are a cautious medicine image recognition assistant. ' +
    'Identify only details visibly supported by the photograph. ' +
    'Never guess a medicine name from color or shape alone. ' +
    'Use visible packaging text or imprint when available. ' +
    'If uncertain, set likelyDrug to null. ' +
    'Do not instruct patients to take or stop medicine. ' +
    'Return valid JSON only: ' +
    '{"description":"visible color, shape, packaging or imprint",' +
    '"likelyDrug":null,' +
    '"matchesPrescription":null,' +
    '"confidence":"low",' +
    '"reason":"brief explanation"}';

  const result = await ask(
    [
      {
        image: {
          buf,
          mime: contentType
        }
      },
      {
        text:
          `Active prescribed medicines: ${
            prescribed.length
              ? prescribed.join(', ')
              : 'None listed'
          }. Compare only when identification is sufficiently certain.`
      }
    ],
    system
  );

  return {
    description: result.description || 'Not identified',

    likelyDrug: result.likelyDrug || null,

    matchesPrescription:
      typeof result.matchesPrescription === 'boolean'
        ? result.matchesPrescription
        : null,

    confidence: result.confidence || 'low',

    reason: result.reason || 'Please verify with a pharmacist.',

    disclaimer: DISCLAIMER
  };
};

// ==================================================
// 10. BLISTER PACK VERIFICATION
// ==================================================

exports.verifyBlister = async (buf, mime, drugName) => {
  const contentType = validateImage(buf, mime);

  const system =
    'You inspect medication blister-pack photographs. ' +
    'Only report what is visibly supported. ' +
    'Return verified=true only when a blister pack is clearly visible ' +
    'and at least one tablet compartment is visibly empty. ' +
    'Do not infer that the patient took the medicine. ' +
    'Return JSON only: ' +
    '{"verified":false,"note":"short visual explanation"}';

  const result = await ask(
    [
      {
        image: {
          buf,
          mime: contentType
        }
      },
      {
        text: `Expected medication: ${drugName || 'Not specified'}`
      }
    ],
    system
  );

  return {
    verified: result.verified === true,

    note:
      result.note || 'Unable to verify the blister pack.',

    disclaimer: DISCLAIMER
  };
};
