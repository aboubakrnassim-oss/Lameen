import { 
  Controller, 
  Get, 
  Post, 
  Body, 
  Patch, 
  Param, 
  Delete, // ✅ NOUVEL IMPORT
  UseInterceptors, 
  UploadedFiles, 
  UploadedFile,
  BadRequestException,
} from '@nestjs/common';
import { UsersService } from './users.service';
import { CreateUserDto } from './dto/create-user.dto';
import { FileFieldsInterceptor, FileInterceptor } from '@nestjs/platform-express';
import { getStorageConfig } from './storage.config';

@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  @Get('pending')
  findPending() {
    return this.usersService.findPending();
  }

  @Patch(':id/approve')
  approveUser(@Param('id') id: string) {
    return this.usersService.approveUser(+id);
  }

  @Post('register')
  create(@Body() createUserDto: CreateUserDto) {
    return this.usersService.create(createUserDto);
  }

  @Post('signup')
  @UseInterceptors(FileInterceptor('photo', getStorageConfig('profiles')))
  async signup(
    @Body() body: any, 
    @UploadedFile() photo: Express.Multer.File
  ) {
    return this.usersService.signupMobile(body, photo);
  }

  @Post('verify')
  async verify(
    @Body()
    body: { phoneNumber?: string; email?: string; code: string },
  ) {
    const identifier = body.phoneNumber ?? body.email;
    if (!identifier) {
      throw new BadRequestException('phoneNumber or email is required');
    }
    return this.usersService.verifyOtp(identifier, body.code);
  }

  @Post('login')
  login(@Body() loginDto: any) {
    return this.usersService.login(loginDto.phoneNumber, loginDto.password);
  }

  @Get()
  findAll() {
    return this.usersService.findAll();
  }

  @Get(':id')
  findOne(@Param('id') id: string) {
    return this.usersService.findOne(+id);
  }

  // --- PORTFOLIO ---
  @Post(':id/portfolio')
  @UseInterceptors(FileInterceptor('file', getStorageConfig('portfolio')))
  async uploadPortfolio(
    @Param('id') id: string,
    @UploadedFile() file: Express.Multer.File,
  ) {
    return this.usersService.addToPortfolio(+id, file.filename);
  }

  // ✅ NOUVEAU : Route pour supprimer un fichier du portfolio
  @Delete(':id/portfolio/:filename')
  async removePortfolioItem(
    @Param('id') id: string,
    @Param('filename') filename: string,
  ) {
    return this.usersService.removeFromPortfolio(+id, filename);
  }

  // --- RESTE DES ROUTES ---
  @Patch(':id')
  update(@Param('id') id: string, @Body() updateData: any) {
    return this.usersService.update(+id, updateData);
  }
  
  @Post('verify-request')
  @UseInterceptors(
    FileFieldsInterceptor(
      [
        { name: 'docSelfie', maxCount: 1 },
        { name: 'docCinRecto', maxCount: 1 },
        { name: 'docCinVerso', maxCount: 1 },
        { name: 'docWorkshop', maxCount: 1 },
        { name: 'docModel7', maxCount: 1 },
        { name: 'docStatutes', maxCount: 1 },
        { name: 'docTax', maxCount: 1 },
        { name: 'docHq', maxCount: 1 },
      ],
      getStorageConfig('verification_docs'),
    ),
  )
  async verifyRequest(
    @Body() body: any,
    @UploadedFiles()
    files: {
      docSelfie?: Express.Multer.File[];
      docCinRecto?: Express.Multer.File[];
      docCinVerso?: Express.Multer.File[];
      docWorkshop?: Express.Multer.File[];
      docModel7?: Express.Multer.File[];
      docStatutes?: Express.Multer.File[];
      docTax?: Express.Multer.File[];
      docHq?: Express.Multer.File[];
    },
  ) {
    return this.usersService.verifyRequest(body.userId, body.workshopAddress, files);
  }

  // ⚠️ DEV UNIQUEMENT : SUPPRESSION TOTALE
  @Delete('dev/all')
  deleteAllDev() {
    return this.usersService.deleteAllDev();
  }
}