import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  UseInterceptors,
  UploadedFiles,
} from '@nestjs/common';
import { FileFieldsInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';
import { QuotesService } from './quotes.service';

@Controller('quotes')
export class QuotesController {
  constructor(private readonly quotesService: QuotesService) {}

  @Post()
  @UseInterceptors(
    FileFieldsInterceptor(
      [
        { name: 'photos', maxCount: 10 },
        { name: 'video', maxCount: 5 },
        { name: 'audio', maxCount: 1 },
        { name: 'pdf', maxCount: 1 },
      ],
      {
        storage: diskStorage({
          destination: './uploads',
          filename: (req, file, callback) => {
            const uniqueSuffix =
              Date.now() + '-' + Math.round(Math.random() * 1e9);
            const ext = extname(file.originalname);
            callback(null, `${file.fieldname}-${uniqueSuffix}${ext}`);
          },
        }),
      },
    ),
  )
  create(
    @Body() body: any,
    @UploadedFiles()
    files: {
      photos?: Express.Multer.File[];
      video?: Express.Multer.File[];
      audio?: Express.Multer.File[];
      pdf?: Express.Multer.File[];
    },
  ) {
    let photoUrls: string[] | undefined = body.photoUrls;
    let videoUrls: string[] | undefined = body.videoUrls;
    let audioUrl: string | undefined = body.audioUrl;
    let pdfUrl: string | undefined = body.pdfUrl;

    if (files?.photos?.length) {
      const paths = files.photos.map((f) => f.filename);
      photoUrls = paths;
    }
    if (files?.video?.length) {
      const paths = files.video.map((f) => f.filename);
      videoUrls = paths;
    }
    if (files?.audio?.length) {
      audioUrl = files.audio[0].filename;
    }
    if (files?.pdf?.length) {
      pdfUrl = files.pdf[0].filename;
    }

    return this.quotesService.create({
      jobId: Number(body.jobId),
      artisanId: Number(body.artisanId),
      amount: Number(body.amount),
      delay: body.delay,
      conditions: body.conditions,
      validity: body.validity,
      clientComment: body.clientComment,
      photoUrls,
      videoUrls,
      audioUrl,
      pdfUrl,
      status: body.status,
    });
  }

  @Get('job/:jobId')
  findByJob(@Param('jobId') jobId: string) {
    return this.quotesService.findByJob(+jobId);
  }

  @Get(':id')
  findOne(@Param('id') id: string) {
    return this.quotesService.findOne(+id);
  }

  @Patch(':id/accept')
  acceptQuote(@Param('id') id: string, @Body('clientId') clientId: number) {
    return this.quotesService.acceptQuote(+id, clientId);
  }
}

