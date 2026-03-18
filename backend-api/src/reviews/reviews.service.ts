import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Review } from './review.entity';
import { Job } from '../jobs/job.entity';
import { User } from '../users/user.entity';

@Injectable()
export class ReviewsService {
  constructor(
    @InjectRepository(Review) private reviewsRepository: Repository<Review>,
    @InjectRepository(Job) private jobsRepository: Repository<Job>,
    @InjectRepository(User) private usersRepository: Repository<User>,
  ) {}

  async create(body: any): Promise<Review> {
    const { jobId, clientId, quality, cleanliness, deadlines, behavior, comment } = body;

    const job = await this.jobsRepository.findOne({ where: { id: jobId }, relations: ['client', 'artisan'] });

    if (!job) throw new Error("Job introuvable");
    if (job.client.id !== clientId) throw new Error("Vous n'êtes pas le client de ce job");
    if (job.status !== 'TAKEN') throw new Error("Le job n'est pas en cours");
    if (!job.artisan) throw new Error("Aucun artisan assigné");

    const review = new Review();
    review.quality = quality;
    review.cleanliness = cleanliness;
    review.deadlines = deadlines;
    review.behavior = behavior;
    review.comment = comment;
    review.averageRating = (quality + cleanliness + deadlines + behavior) / 4;
    
    review.job = job;
    review.client = job.client;
    review.artisan = job.artisan;

    const savedReview = await this.reviewsRepository.save(review);

    job.status = 'COMPLETED';
    await this.jobsRepository.save(job);

    await this.updateArtisanGlobalRating(job.artisan.id);

    return savedReview;
  }

  // --- AJOUT POUR LE PROFIL ---
  async findByArtisan(artisanId: number): Promise<Review[]> {
    return this.reviewsRepository.find({
      where: { artisan: { id: artisanId } },
      relations: ['client'],
      order: { createdAt: 'DESC' },
    });
  }

  private async updateArtisanGlobalRating(artisanId: number) {
    const reviews = await this.reviewsRepository.find({ where: { artisan: { id: artisanId } } });
    
    if (reviews.length > 0) {
      const sum = reviews.reduce((a, b) => a + b.averageRating, 0);
      const globalAvg = sum / reviews.length;

      const artisan = await this.usersRepository.findOne({ where: { id: artisanId } });
      if (artisan) {
        artisan.globalRating = parseFloat(globalAvg.toFixed(1));
        artisan.reviewCount = reviews.length;
        await this.usersRepository.save(artisan);
      }
    }
  }
}