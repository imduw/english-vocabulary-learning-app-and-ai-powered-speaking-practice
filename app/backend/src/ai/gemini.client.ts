import { Inject, Injectable } from '@nestjs/common';
import { GoogleGenAI, ThinkingLevel } from '@google/genai';
import type { AppConfig } from '../config';
import { APP_CONFIG } from '../database/database.service';
import { GeminiClient, GeminiRequest, GeminiResult } from './ai.types';

@Injectable()
export class GoogleGeminiClient extends GeminiClient {
  private sdk?: GoogleGenAI;
  constructor(@Inject(APP_CONFIG) private readonly config: AppConfig) { super(); }

  async generate(request: GeminiRequest): Promise<GeminiResult> {
    const apiKey = this.config.ai?.apiKey;
    if (!apiKey) throw new Error('Gemini is not configured');
    // vertexai is explicit so GOOGLE_GENAI_USE_VERTEXAI cannot redirect requests.
    this.sdk ??= new GoogleGenAI({ apiKey, vertexai: false });
    // No httpOptions.retryOptions: the SDK then sends once and AiService owns the
    // single retry. No httpOptions.timeout either: it is also sent as a server
    // deadline, which Gemini rejects when short. abortSignal bounds the call here.
    const response = await this.sdk.models.generateContent({
      model: request.model,
      contents: [{ role: 'user', parts: [{ text: request.userContent }] }],
      config: {
        systemInstruction: request.systemInstruction,
        responseMimeType: 'application/json',
        responseJsonSchema: request.responseSchema,
        maxOutputTokens: request.maxOutputTokens,
        // Both model families ignore temperature/top_p/top_k. MINIMAL keeps
        // Flash-Lite fast, but Gemini 3.8 Flash rejects it.
        thinkingConfig: { thinkingLevel: request.thinking === 'minimal' ? ThinkingLevel.MINIMAL : ThinkingLevel.LOW },
        abortSignal: request.signal,
      },
    });
    const candidate = response.candidates?.[0];
    const usage = response.usageMetadata;
    return {
      // Thought parts are not part of the answer.
      text: candidate?.content?.parts?.filter(part => !part.thought).map(part => part.text ?? '').join(''),
      finishReason: candidate?.finishReason,
      blockReason: response.promptFeedback?.blockReason,
      usage: usage && {
        inputTokens: usage.promptTokenCount,
        outputTokens: usage.candidatesTokenCount,
        thoughtTokens: usage.thoughtsTokenCount,
      },
    };
  }
}
