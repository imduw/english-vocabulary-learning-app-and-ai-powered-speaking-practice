// Manual check that GEMINI_API_KEY can reach the configured models. It spends a
// few tokens per model and never prints the key or provider error text.
//   node --env-file=.env scripts/check-gemini.mjs
import { GoogleGenAI, ThinkingLevel } from '@google/genai';

const apiKey = process.env.GEMINI_API_KEY;
if (!apiKey) { console.error('GEMINI_API_KEY is not set'); process.exit(1); }
const ai = new GoogleGenAI({ apiKey, vertexai: false });
const models = [
  process.env.GEMINI_VOCABULARY_MODEL || 'gemini-3.5-flash-lite',
  process.env.GEMINI_ROLEPLAY_MODEL || 'gemini-3.5-flash-lite',
];
for (const model of models) {
  const started = performance.now();
  try {
    const response = await ai.models.generateContent({
      model, contents: 'Set ok to true.',
      config: {
        responseMimeType: 'application/json',
        responseJsonSchema: { type: 'object', properties: { ok: { type: 'boolean' } }, required: ['ok'] },
        thinkingConfig: { thinkingLevel: ThinkingLevel.LOW },
        abortSignal: AbortSignal.timeout(30000),
      },
    });
    if (JSON.parse(response.text ?? '').ok !== true) throw new Error('unexpected reply');
    console.log(`OK   ${model} (${Math.round(performance.now() - started)} ms)`);
  } catch (error) {
    console.error(`FAIL ${model} (${error.status ? 'HTTP ' + error.status : error.name})`);
    process.exitCode = 1;
  }
}
