import { 
  Controller, 
  Get, 
  Post, 
  Body, 
  Patch, 
  Param, 
  Delete, 
  Query, 
  UseInterceptors, 
  UploadedFiles 
} from '@nestjs/common';
import { JobsService } from './jobs.service';
import { CreateJobDto } from './dto/create-job.dto';
import { UpdateJobDto } from './dto/update-job.dto';
import { FileFieldsInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';

@Controller('jobs')
export class JobsController {
  constructor(private readonly jobsService: JobsService) {}

  @Post()
  @UseInterceptors(FileFieldsInterceptor([
    { name: 'photos', maxCount: 5 },
    { name: 'video', maxCount: 5 },
    { name: 'audio', maxCount: 1 },
  ], {
    storage: diskStorage({
      destination: './uploads',
      filename: (req, file, callback) => {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
        const ext = extname(file.originalname);
        callback(null, `${file.fieldname}-${uniqueSuffix}${ext}`);
      },
    }),
  }))
  create(
    @Body() createJobDto: CreateJobDto,
    @UploadedFiles() files: { photos?: Express.Multer.File[], video?: Express.Multer.File[], audio?: Express.Multer.File[] },
  ) {
    if (files.photos) {
      const paths = files.photos.map(f => f.filename);
      createJobDto.photoUrls = paths; 
    }
    if (files.video && files.video.length > 0) {
      createJobDto.videoUrls = files.video.map(v => v.filename);
    }
    if (files.audio && files.audio.length > 0) {
      createJobDto.audioUrl = files.audio[0].filename;
    }

    return this.jobsService.create(createJobDto);
  }

  @Get()
  findAll(@Query('clientId') clientId?: string, @Query('artisanId') artisanId?: string) {
    if (clientId) {
      return this.jobsService.findByClient(+clientId);
    }
    if (artisanId) {
      return this.jobsService.findAvailableForArtisan(+artisanId);
    }
    return this.jobsService.findAll();
  }

  @Get('artisan/:id')
  findArtisanHistory(@Param('id') id: string) {
    return this.jobsService.findArtisanHistory(+id);
  }

  @Get(':id')
  findOne(@Param('id') id: string) {
    return this.jobsService.findOne(+id);
  }

  @Patch(':id')
  @UseInterceptors(FileFieldsInterceptor([
    { name: 'photos', maxCount: 5 },
    { name: 'video', maxCount: 5 },
    { name: 'audio', maxCount: 1 },
  ], {
    storage: diskStorage({
      destination: './uploads',
      filename: (req, file, callback) => {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
        const ext = extname(file.originalname);
        callback(null, `${file.fieldname}-${uniqueSuffix}${ext}`);
      },
    }),
  }))
  update(
    @Param('id') id: string, 
    @Body() updateJobDto: UpdateJobDto,
    @UploadedFiles() files: { photos?: Express.Multer.File[], video?: Express.Multer.File[], audio?: Express.Multer.File[] },
  ) {
    return this.jobsService.update(+id, updateJobDto, files);
  }

  @Patch(':id/accept')
  acceptJob(@Param('id') id: string, @Body('artisanId') artisanId: number) {
    return this.jobsService.acceptJob(+id, artisanId);
  }

  @Patch(':id/withdraw')
  withdrawJob(@Param('id') id: string, @Body('artisanId') artisanId: number) {
    return this.jobsService.withdrawJob(+id, artisanId);
  }

  @Patch(':id/reject')
  rejectArtisan(@Param('id') id: string, @Body('clientId') clientId: number) {
    return this.jobsService.rejectArtisan(+id, +clientId);
  }

  // ✅ NOUVELLE ROUTE : CONFIRMATION DE PAIEMENT VIA SCAN QR
  @Patch(':id/confirm-payment')
  confirmPayment(
    @Param('id') id: string, 
    @Body('amount') amount: number
  ) {
    return this.jobsService.confirmCashPayment(+id, amount);
  }

  @Delete(':id')
  remove(@Param('id') id: string) {
    return this.jobsService.remove(+id);
  }
}