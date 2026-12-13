import {Body,Controller,Headers,HttpCode,Post,Query,Res,UseGuards} from '@nestjs/common';
import {Response} from 'express';
import {ApiError} from '../common/api-error';
import {AuthSessionService} from './auth-session.service';
import {AuthRateGuard} from './auth-rate.guard';
import {AuthGuard,CurrentUser} from './auth.guard';
import {AuthAction} from './auth-input';

@Controller('api/v1/auth')
@UseGuards(AuthRateGuard)
export class AuthController {
  constructor(private readonly sessions:AuthSessionService){}
  @Post('register') @HttpCode(200)
  register(@Body()body:unknown,@Query()query:unknown,@Res({passthrough:true})response:Response){return this.call('register',body,query,response);}
  @Post('login') @HttpCode(200)
  login(@Body()body:unknown,@Query()query:unknown,@Res({passthrough:true})response:Response){return this.call('login',body,query,response);}
  @Post('refresh') @HttpCode(200)
  refresh(@Body()body:unknown,@Query()query:unknown,@Res({passthrough:true})response:Response){return this.call('refresh',body,query,response);}
  @Post('forgot-password') @HttpCode(200)
  async forgotPassword(@Body()body:unknown,@Query()query:unknown,@Res({passthrough:true})response:Response){
    try{return await this.sessions.recover(body,query);}
    catch(error){if(error instanceof ApiError&&[429,503].includes(error.getStatus()))response.setHeader('Retry-After','60');throw error;}
  }
  @Post('logout') @HttpCode(200) @UseGuards(AuthGuard)
  async logout(@CurrentUser()_userId:string,@Headers('authorization')authorization:string,@Body()body:unknown,@Query()query:Record<string,unknown>,@Res({passthrough:true})response:Response){
    if(Object.keys(query).length||(body!==undefined&&(!body||typeof body!=='object'||Array.isArray(body)||Object.keys(body).length)))throw new ApiError(422,'VALIDATION_ERROR','Invalid logout request');
    try{return await this.sessions.revoke(authorization!.slice(7));}
    catch(error){if(error instanceof ApiError&&[429,503].includes(error.getStatus()))response.setHeader('Retry-After','60');throw error;}
  }
  private async call(action:AuthAction,body:unknown,query:unknown,response:Response){
    try{return await this.sessions.exchange(action,body,query);}
    catch(error){if(error instanceof ApiError&&[429,503].includes(error.getStatus()))response.setHeader('Retry-After','60');throw error;}
  }
}
