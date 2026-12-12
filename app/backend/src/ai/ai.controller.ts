import { Body, CallHandler, Controller, ExecutionContext, HttpCode, Injectable, NestInterceptor, Post, UseGuards, UseInterceptors } from '@nestjs/common';
import { Response } from 'express';
import { catchError, map, throwError } from 'rxjs';
import { AuthGuard, CurrentUser } from '../auth/auth.guard';
import { ApiError } from '../common/api-error';
import { AiService } from './ai.service';

@Injectable()
export class AiResponseInterceptor implements NestInterceptor {
  intercept(context: ExecutionContext, next: CallHandler) {
    const response = context.switchToHttp().getResponse<Response>();
    response.setHeader('Cache-Control', 'no-store');
    return next.handle().pipe(
      map(data => ({ status: 'ok', data, error: null, metadata: { requestId: response.locals.requestId } })),
      catchError(error => {
        const seconds = error instanceof ApiError ? error.details?.retry_after_seconds : undefined;
        if (typeof seconds === 'number') response.setHeader('Retry-After', seconds);
        return throwError(() => error);
      }),
    );
  }
}

@Controller('api/v1/ai')
@UseGuards(AuthGuard)
@UseInterceptors(AiResponseInterceptor)
export class AiController {
  constructor(private readonly ai: AiService) {}
  @Post('vocabulary/explanations') @HttpCode(200)
  explain(@CurrentUser() user: string, @Body() body: unknown) { return this.ai.explain(user, body); }
  @Post('vocabulary/examples') @HttpCode(200)
  examples(@CurrentUser() user: string, @Body() body: unknown) { return this.ai.examples(user, body); }
  @Post('roleplay/turns') @HttpCode(200)
  roleplay(@CurrentUser() user: string, @Body() body: unknown) { return this.ai.roleplay(user, body); }
}
