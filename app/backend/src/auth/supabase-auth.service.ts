import { Inject, Injectable, Logger, ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import { createRemoteJWKSet, errors, jwtVerify } from 'jose';
import { AppConfig } from '../config';
import { APP_CONFIG } from '../database/database.service';

const issuedAtClockToleranceSeconds = 60;

@Injectable()
export class SupabaseAuthService {
  private readonly logger = new Logger(SupabaseAuthService.name);
  private readonly keys?: ReturnType<typeof createRemoteJWKSet>;
  constructor(@Inject(APP_CONFIG) private readonly config: AppConfig) {
    if (config.auth) this.keys = createRemoteJWKSet(new URL(config.auth.jwksUrl), {
      timeoutDuration: 3000, cooldownDuration: 30000, cacheMaxAge: 600000,
    });
  }

  async verify(token: string): Promise<string> {
    if (!this.keys || !this.config.auth) throw new ServiceUnavailableException('Authentication is not configured');
    try {
      const { payload } = await jwtVerify(token, this.keys, {
        issuer: this.config.auth.issuer, audience: 'authenticated', algorithms: ['ES256', 'RS256'],
        requiredClaims: ['sub', 'exp', 'iat', 'role', 'aud', 'iss'], clockTolerance: 5,
      });
      const now = Date.now() / 1000;
      const reasonCode = payload.role !== 'authenticated' ? 'ROLE_NOT_AUTHENTICATED'
        : payload.is_anonymous === true ? 'ANONYMOUS_SESSION'
        : typeof payload.sub !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(payload.sub) ? 'INVALID_SUBJECT'
        : typeof payload.iat !== 'number' ? 'INVALID_ISSUED_AT'
        : payload.iat > now + issuedAtClockToleranceSeconds ? 'ISSUED_AT_IN_FUTURE'
        : undefined;
      if (reasonCode) {
        this.logger.warn({
          event: 'supabase_jwt_verification_failed',
          reasonCode,
          ...(reasonCode === 'ISSUED_AT_IN_FUTURE' && typeof payload.iat === 'number'
            ? { issuedAtAheadSeconds: Math.ceil(payload.iat - now) }
            : {}),
        });
        throw new UnauthorizedException();
      }
      if (typeof payload.sub !== 'string') throw new UnauthorizedException();
      return payload.sub.toLowerCase();
    } catch (error) {
      if (error instanceof UnauthorizedException) throw error;
      if (error instanceof errors.JOSEError) {
        const reasonCode = /^[A-Z0-9_]{1,64}$/.test(error.code) ? error.code : 'JOSE_ERROR';
        this.logger.warn({ event: 'supabase_jwt_verification_failed', reasonCode });
        if (!['ERR_JWKS_TIMEOUT', 'ERR_JWKS_INVALID'].includes(error.code)) throw new UnauthorizedException();
      } else {
        this.logger.warn({ event: 'supabase_jwt_verification_failed', reasonCode: 'JWKS_UNAVAILABLE' });
      }
      throw new ServiceUnavailableException('Authentication keys unavailable');
    }
  }
}
