import { Provider } from '@nestjs/common';
import { AiController, AiResponseInterceptor } from './ai.controller';
import { AiQuota } from './ai-quota';
import { AiService } from './ai.service';
import { GeminiClient } from './ai.types';
import { DictionaryFallback } from './dictionary-fallback.service';
import { ExplanationCache } from './explanation-cache';
import { GoogleGeminiClient } from './gemini.client';

// Registered in AppModule, which already owns APP_CONFIG and AuthGuard. Spreading
// these avoids a second config and JWKS verifier without refactoring other modules.
export const aiControllers = [AiController];
export const aiProviders: Provider[] = [AiService, AiQuota, ExplanationCache, DictionaryFallback, AiResponseInterceptor, { provide: GeminiClient, useClass: GoogleGeminiClient }];
