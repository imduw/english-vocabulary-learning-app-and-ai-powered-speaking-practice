import { Body, Controller, Get, HttpCode, HttpException, Post, Query, Res, UseGuards } from '@nestjs/common';
import type { Response } from 'express';
import { AuthGuard, CurrentUser } from '../auth/auth.guard';
import { ProgressService } from './progress.service';
@Controller('api/v1/progress')
@UseGuards(AuthGuard)
export class ProgressController {
  constructor(private readonly progress:ProgressService){}
  private async withRetryAfter<T>(response:Response,request:()=>Promise<T>){
    try{return await request();}
    catch(error){
      if(error instanceof HttpException&&error.getStatus()===503)response.setHeader('Retry-After','1');
      throw error;
    }
  }
  @Post('review') @HttpCode(200)
  review(@CurrentUser() user:string,@Body() body:unknown,@Res({passthrough:true}) response:Response){return this.withRetryAfter(response,()=>this.progress.review(user,body));}
  @Get('summary')
  summary(@CurrentUser() user:string,@Query() query:unknown,@Res({passthrough:true}) response:Response){return this.withRetryAfter(response,()=>this.progress.summary(user,query));}
  @Get('history')
  history(@CurrentUser() user:string,@Query() query:unknown,@Res({passthrough:true}) response:Response){return this.withRetryAfter(response,()=>this.progress.history(user,query));}
  @Get('changes')
  changes(@CurrentUser() user:string,@Query() query:unknown,@Res({passthrough:true}) response:Response){return this.withRetryAfter(response,()=>this.progress.changes(user,query));}
}
