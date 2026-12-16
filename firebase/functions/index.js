/**
 * VitaSync Gemini proxy.
 *
 * The app never talks to Google's Generative Language API directly and
 * never ships a Gemini API key. It calls this Cloud Function instead,
 * which holds the real key as a Firebase secret (server-side only) and
 * forwards a server-built prompt to Gemini.
 *
 * Security properties:
 *  - GEMINI_API_KEY lives only in Firebase Secret Manager — never in the
 *    app bundle, never in git.
 *  - Callers must present X-App-Token, checked against the APP_PROXY_TOKEN
 *    secret. This token is app-identifying, not the billed Gemini key, so
 *    it can be rotated independently and carries no Google Cloud access by
 *    itself if it ever leaked.
 *  - The prompt is built here from numeric inputs only (clamped to sane
 *    physiological ranges), not from client-supplied text, so a caller
 *    can't inject arbitrary text into the prompt sent to Gemini.
 *
 * For stronger protection against a determined reverse-engineer extracting
 * APP_PROXY_TOKEN from the binary, add Firebase App Check (DeviceCheck /
 * App Attest) in front of this function — see the README in this folder.
 */

const { onRequest } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");

const geminiApiKey = defineSecret("GEMINI_API_KEY");
const appProxyToken = defineSecret("APP_PROXY_TOKEN");

const GEMINI_MODEL = "gemini-2.5-flash";
const MAX_GEMINI_ATTEMPTS = 3;

exports.generateInsight = onRequest(
  {
    secrets: [geminiApiKey, appProxyToken],
    cors: false,
    timeoutSeconds: 60,
    region: "us-central1",
  },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }

    const providedToken = req.get("X-App-Token");
    if (!providedToken || !timingSafeEqual(providedToken, appProxyToken.value())) {
      res.status(401).json({ error: "Unauthorized" });
      return;
    }

    const input = parseHealthInput(req.body);
    if (!input) {
      res.status(400).json({ error: "Invalid body" });
      return;
    }

    const prompt = buildPrompt(input);

    try {
      const insight = await callGeminiWithRetry(prompt, geminiApiKey.value());
      res.status(200).json({ insight });
    } catch (err) {
      logger.error("Gemini call failed", err);
      // Fail soft with the same user-facing copy the app already shows —
      // never leak upstream error details to the client.
      res.status(200).json({
        insight: "Could not generate insight right now. Try again later.",
      });
    }
  }
);

// MARK: - Input validation

function parseHealthInput(body) {
  if (!body || typeof body !== "object") return null;

  const { steps, restingHR, hrv, sleepHours } = body;
  if (
    !isFiniteNumber(steps) ||
    !isFiniteNumber(restingHR) ||
    !isFiniteNumber(hrv) ||
    !isFiniteNumber(sleepHours)
  ) {
    return null;
  }

  // Clamp to sane physiological ranges. This is defense in depth: it keeps
  // bad or adversarial input from distorting the prompt we send to Gemini,
  // on top of the type check above.
  return {
    steps: clamp(Math.round(steps), 0, 100000),
    restingHR: clamp(restingHR, 20, 220),
    hrv: clamp(hrv, 0, 300),
    sleepHours: clamp(sleepHours, 0, 24),
  };
}

function isFiniteNumber(value) {
  return typeof value === "number" && Number.isFinite(value);
}

function clamp(value, min, max) {
  return Math.min(Math.max(value, min), max);
}

// MARK: - Prompt (server-owned — the client never sends prompt text)

function buildPrompt({ steps, restingHR, hrv, sleepHours }) {
  return `You are VitaSync, a warm and knowledgeable personal health coach AI.

Analyze this person's health data from today and last night:
- Steps today: ${steps}
- Resting heart rate: ${Math.round(restingHR)} bpm
- Heart rate variability (HRV): ${Math.round(hrv)} ms
- Sleep last night: ${sleepHours.toFixed(1)} hours

Write a personalized health insight in exactly 2-3 sentences.

Rules:
- Be warm, specific, and encouraging — not generic
- Reference at least one actual number from the data
- End with one clear, actionable suggestion for today
- Do NOT use bullet points or markdown formatting
- Do NOT start with "Based on your data" or similar
- Write as if you know this person well
- Write exactly 2 complete sentences maximum
- Never end mid-sentence — always finish your thought completely
- Maximum 55 words total`;
}

// MARK: - Gemini call

async function callGeminiWithRetry(prompt, apiKey) {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${apiKey}`;
  const body = JSON.stringify({
    contents: [{ role: "user", parts: [{ text: prompt }] }],
    generationConfig: { temperature: 0.8, maxOutputTokens: 256, topP: 0.9 },
  });

  for (let attempt = 1; attempt <= MAX_GEMINI_ATTEMPTS; attempt++) {
    const response = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body,
    });

    if (response.status === 429 && attempt < MAX_GEMINI_ATTEMPTS) {
      logger.warn(`Gemini rate limited, retrying (attempt ${attempt})`);
      await sleep(attempt * 2000);
      continue;
    }

    if (!response.ok) {
      const text = await response.text();
      throw new Error(`Gemini error ${response.status}: ${text}`);
    }

    return parseGeminiResponse(await response.json());
  }

  throw new Error("Gemini rate-limited after retries");
}

function parseGeminiResponse(json) {
  const text = json?.candidates?.[0]?.content?.parts?.[0]?.text;
  if (typeof text !== "string" || text.length === 0) {
    throw new Error("Could not parse Gemini response");
  }
  return text.trim();
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

// MARK: - Constant-time token comparison (avoid leaking token length/content via timing)

function timingSafeEqual(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) {
    return false;
  }
  let mismatch = 0;
  for (let i = 0; i < a.length; i++) {
    mismatch |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return mismatch === 0;
}
