import type { PoolConfig } from 'pg';
import { readFileSync } from 'node:fs';
import { isIP } from 'node:net';

export interface AppConfig {
  port: number;
  corsOrigins?: string[];
  database: PoolConfig;
  auth?: { issuer: string; jwksUrl: string; publishableKey?: string };
  ocr?: { warmup: boolean; engine?: 'native'|'wasm' };
  /** Absent without GEMINI_API_KEY: AI routes then answer 503. */
  ai?: { apiKey: string; vocabularyModel: string; vocabularyThinking: 'minimal'|'low'; cacheTtlMs: number; roleplayModel: string; timeoutMs: number; requestsPerMinute: number; requestsPerDay: number; roleplayIdleMinutes: number };
  speech?: { apiKey: string; model: string; timeoutMs: number };
}

function integer(env: NodeJS.ProcessEnv, key: string, fallback: number, max: number): number {
  const raw = env[key] ?? String(fallback);
  if (!/^\d+$/.test(raw) || Number(raw) < 1 || Number(raw) > max) {
    throw new Error(`Invalid ${key}`);
  }
  return Number(raw);
}

function isPrivateIpv4(host: string): boolean {
  if (isIP(host) !== 4) return false;
  const [first, second] = host.split('.').map(Number);
  return first === 10 || (first === 172 && second >= 16 && second <= 31) || (first === 192 && second === 168);
}

export function readConfig(env: NodeJS.ProcessEnv = process.env): AppConfig {
  const connectionString = env.DATABASE_URL;
  if (!connectionString) throw new Error('DATABASE_URL is required');
  let parsed: URL;
  try { parsed = new URL(connectionString); } catch { throw new Error('Invalid DATABASE_URL'); }
  if (!['postgres:', 'postgresql:'].includes(parsed.protocol) || !parsed.hostname || parsed.pathname.length < 2) {
    throw new Error('Invalid DATABASE_URL');
  }
  // URL SSL parameters override pg's SSL object. Reject rather than weaken TLS.
  if ([...parsed.searchParams.keys()].some(key => key.toLowerCase().startsWith('ssl'))) {
    throw new Error('Configure DATABASE_SSL separately from DATABASE_URL');
  }
  const ssl = env.DATABASE_SSL ?? 'true';
  if (!['true', 'false'].includes(ssl)) throw new Error('Invalid DATABASE_SSL');
  const local = ['localhost', '127.0.0.1', '[::1]', 'db'].includes(parsed.hostname);
  if (ssl === 'false' && (!local || env.NODE_ENV === 'production')) {
    throw new Error('TLS is required for non-local or production databases');
  }
  const timeout = integer(env, 'DATABASE_TIMEOUT_MS', 3000, 30000);
  let auth: AppConfig['auth'];
  if (env.SUPABASE_URL) {
    let url: URL;
    try { url = new URL(env.SUPABASE_URL); } catch { throw new Error('Invalid SUPABASE_URL'); }
    const localAuth = ['localhost', '127.0.0.1', '[::1]'].includes(url.hostname);
    if (url.username || url.password || url.search || url.hash || url.pathname !== '/'
      || (url.protocol !== 'https:' && !(url.protocol === 'http:' && localAuth && ['test', 'development'].includes(env.NODE_ENV ?? '')))) {
      throw new Error('SUPABASE_URL must be a trusted HTTPS origin (local HTTP only in test/development)');
    }
    auth = { issuer: `${url.origin}/auth/v1`, jwksUrl: `${url.origin}/auth/v1/.well-known/jwks.json` };
  } else if (env.NODE_ENV === 'production') {
    throw new Error('SUPABASE_URL is required in production');
  }
  if(env.SUPABASE_PUBLISHABLE_KEY){
    if(!auth||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(env.SUPABASE_PUBLISHABLE_KEY)||env.SUPABASE_PUBLISHABLE_KEY.length>2048)throw new Error('Invalid SUPABASE_PUBLISHABLE_KEY');
    auth.publishableKey=env.SUPABASE_PUBLISHABLE_KEY;
  }
  const ocrWarmup=env.OCR_WARMUP??(env.NODE_ENV==='test'?'false':'true');
  const corsOrigins=(env.CORS_ORIGINS??'').split(',').map(value=>value.trim()).filter(Boolean);
  for(const origin of corsOrigins){
    let url:URL;try{url=new URL(origin);}catch{throw new Error('Invalid CORS_ORIGINS');}
    const localHttpHost=['localhost','127.0.0.1','[::1]'].includes(url.hostname);
    const privateDevelopmentHttp=env.NODE_ENV==='development'&&isPrivateIpv4(url.hostname);
    if(url.origin!==origin||url.username||url.password||!['https:','http:'].includes(url.protocol)||(url.protocol==='http:'&&(env.NODE_ENV==='production'||(!localHttpHost&&!privateDevelopmentHttp))))throw new Error('Invalid CORS_ORIGINS');
  }
  if (!['true','false'].includes(ocrWarmup)) throw new Error('Invalid OCR_WARMUP');
  const ocrEngine=env.OCR_ENGINE??'wasm';
  if(!['native','wasm'].includes(ocrEngine))throw new Error('Invalid OCR_ENGINE');
  // Validated even without a key, so a typo fails at startup rather than later.
  const model = (key: string, fallback: string) => {
    const value = env[key] || fallback;
    if (!/^[a-z0-9][a-z0-9.-]{0,99}$/.test(value)) throw new Error(`Invalid ${key}`);
    return value;
  };
  const thinking = env.GEMINI_VOCABULARY_THINKING || 'minimal';
  if (thinking !== 'minimal' && thinking !== 'low') throw new Error('Invalid GEMINI_VOCABULARY_THINKING');
  const aiSettings = {
    vocabularyThinking: thinking as 'minimal' | 'low',
    cacheTtlMs: integer(env, 'AI_CACHE_TTL_SECONDS', 86400, 2592000) * 1000,
    roleplayIdleMinutes: integer(env, 'AI_ROLEPLAY_IDLE_MINUTES', 30, 1440),
    vocabularyModel: model('GEMINI_VOCABULARY_MODEL', 'gemini-3.5-flash-lite'),
    roleplayModel: model('GEMINI_ROLEPLAY_MODEL', 'gemini-3.5-flash-lite'),
    timeoutMs: integer(env, 'AI_TIMEOUT_MS', 10000, 60000),
    requestsPerMinute: integer(env, 'AI_REQUESTS_PER_MINUTE', 10, 1000),
    requestsPerDay: integer(env, 'AI_REQUESTS_PER_DAY', 100, 100000),
  };
  const apiKey = env.GEMINI_API_KEY;
  if (apiKey && !/^[\x21-\x7e]{1,512}$/.test(apiKey)) throw new Error('Invalid GEMINI_API_KEY');
  let speech: AppConfig['speech'];
  if (env.DEEPGRAM_API_KEY) {
    const model = env.DEEPGRAM_MODEL || 'nova-3';
    if (!/^[a-z0-9-]{1,64}$/.test(model)) throw new Error('Invalid DEEPGRAM_MODEL');
    if (!/^[\x21-\x7e]+$/.test(env.DEEPGRAM_API_KEY)) throw new Error('Invalid DEEPGRAM_API_KEY');
    speech = { apiKey: env.DEEPGRAM_API_KEY, model, timeoutMs: integer(env, 'DEEPGRAM_TIMEOUT_MS', 5000, 30000) };
  }
  return {
    ai: apiKey ? { apiKey, ...aiSettings } : undefined,
    corsOrigins,
    speech,
    ocr: {warmup:ocrWarmup==='true',engine:ocrEngine as 'native'|'wasm'},
    auth,
    port: integer(env, 'PORT', 3000, 65535),
    database: {
      connectionString,
      ssl: ssl === 'true' ? { rejectUnauthorized: true, ...(env.DATABASE_CA_FILE ? { ca: readFileSync(env.DATABASE_CA_FILE, 'utf8') } : {}) } : false,
      max: integer(env, 'DATABASE_POOL_MAX', 5, 20),
      connectionTimeoutMillis: timeout,
      idleTimeoutMillis: 30000,
      statement_timeout: timeout,
      query_timeout: timeout,
      application_name: 'vocabulary-backend',
    },
  };
}
