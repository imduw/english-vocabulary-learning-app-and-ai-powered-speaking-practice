export type AiFeature = 'explanation' | 'examples' | 'roleplay';

export type Thinking = 'minimal' | 'low';

export interface GeminiRequest {
  model: string;
  systemInstruction: string;
  /** Learner-controlled data only. Never concatenate it into systemInstruction. */
  userContent: string;
  responseSchema: object;
  maxOutputTokens: number;
  thinking: Thinking;
  signal: AbortSignal;
}

export interface GeminiResult {
  text?: string;
  finishReason?: string;
  blockReason?: string;
  usage?: { inputTokens?: number; outputTokens?: number; thoughtTokens?: number };
}

/** Provider boundary. Tests replace it, so they never call Gemini. */
export abstract class GeminiClient {
  abstract generate(request: GeminiRequest): Promise<GeminiResult>;
}
