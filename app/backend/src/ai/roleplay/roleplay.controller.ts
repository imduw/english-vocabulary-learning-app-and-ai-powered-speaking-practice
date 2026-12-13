import { Body, Controller, Delete, Get, HttpCode, Param, Post, Query, UseGuards, UseInterceptors } from '@nestjs/common';
import { AuthGuard, CurrentUser } from '../../auth/auth.guard';
import { AiResponseInterceptor } from '../ai.controller';
import { RoleplayService } from './roleplay.service';

@Controller('api/v1/ai/roleplay')
@UseGuards(AuthGuard)
@UseInterceptors(AiResponseInterceptor)
export class RoleplayController {
  constructor(private readonly roleplay: RoleplayService) {}
  @Get('personas')
  personas() { return this.roleplay.personas(); }
  @Post('scenarios')
  generateScenario(@CurrentUser() user: string, @Body() body: unknown) { return this.roleplay.generateScenario(user, body); }
  @Post('sessions')
  create(@CurrentUser() user: string, @Body() body: unknown) { return this.roleplay.create(user, body); }
  @Get('sessions')
  list(@CurrentUser() user: string, @Query() query: unknown) { return this.roleplay.list(user, query); }
  @Get('sessions/:id')
  get(@CurrentUser() user: string, @Param('id') id: string) { return this.roleplay.get(user, id); }
  @Delete('sessions/:id') @HttpCode(200)
  delete(@CurrentUser() user: string, @Param('id') id: string) { return this.roleplay.delete(user, id); }
  @Post('sessions/:id/messages') @HttpCode(200)
  send(@CurrentUser() user: string, @Param('id') id: string, @Body() body: unknown) { return this.roleplay.send(user, id, body); }
  @Post('sessions/:id/end') @HttpCode(200)
  end(@CurrentUser() user: string, @Param('id') id: string) { return this.roleplay.end(user, id); }
}
