import { Body, Controller, HttpCode, Post, Res, UseGuards } from '@nestjs/common';
import { Response } from 'express';
import { AuthGuard, CurrentUser } from '../auth/auth.guard';
import { ApiError } from '../common/api-error';
import { parseSpeechTokenInput, SpeechTokenService } from './speech-token.service';

@Controller('api/v1/speech')
@UseGuards(AuthGuard)
export class SpeechController {
  constructor(private readonly tokens: SpeechTokenService) {}

  @Post('token')
  @HttpCode(200)
  async token(@CurrentUser() userId: string, @Body() body: unknown, @Res({ passthrough: true }) response: Response) {
    response.setHeader('Cache-Control', 'no-store');
    const language = parseSpeechTokenInput(body);
    try {
      return { status: 'ok', data: await this.tokens.issue(userId, language), error: null, metadata: {} };
    } catch (error) {
      if (error instanceof ApiError && typeof error.details?.retry_after_seconds === 'number') {
        response.setHeader('Retry-After', String(error.details.retry_after_seconds));
      }
      throw error;
    }
  }
}
