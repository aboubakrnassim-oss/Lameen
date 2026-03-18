import { Controller, Post, Body, Get, Param } from '@nestjs/common';
import { ReviewsService } from './reviews.service';

@Controller('reviews')
export class ReviewsController {
  constructor(private readonly reviewsService: ReviewsService) {}

  @Post()
  create(@Body() body: any) {
    return this.reviewsService.create(body);
  }

  // Route pour le profil
  @Get('artisan/:id')
  findByArtisan(@Param('id') id: string) {
    return this.reviewsService.findByArtisan(+id);
  }
}