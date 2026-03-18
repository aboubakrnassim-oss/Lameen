import { Injectable, NotFoundException, ForbiddenException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Quote } from './quote.entity';
import { Job } from '../jobs/job.entity';
import { User } from '../users/user.entity';

@Injectable()
export class QuotesService {
  constructor(
    @InjectRepository(Quote) private quotesRepository: Repository<Quote>,
    @InjectRepository(Job) private jobsRepository: Repository<Job>,
    @InjectRepository(User) private usersRepository: Repository<User>,
  ) {}

  async create(data: {
    jobId: number;
    artisanId: number;
    amount: number;
    delay: string;
    conditions?: string;
    validity?: string;
    clientComment?: string;
    photoUrls?: string[];
    videoUrls?: string[];
    audioUrl?: string;
    pdfUrl?: string;
    status?: 'BROUILLON' | 'EN_ATTENTE';
  }): Promise<Quote> {
    const job = await this.jobsRepository.findOne({
      where: { id: data.jobId },
      relations: ['client'],
    });
    if (!job) throw new NotFoundException('Chantier introuvable');

    const artisan = await this.usersRepository.findOne({
      where: { id: data.artisanId },
    });
    if (!artisan) throw new NotFoundException('Artisan introuvable');

    // Un seul devis par artisan et par chantier : si déjà existant, on met à jour
    let quote = await this.quotesRepository.findOne({
      where: { jobId: data.jobId, artisanId: data.artisanId },
    });

    if (!quote) {
      quote = this.quotesRepository.create();
      quote.job = job;
      quote.jobId = data.jobId;
      quote.artisan = artisan;
      quote.artisanId = data.artisanId;
    }

    quote.amount = data.amount;
    quote.delay = data.delay;
    quote.conditions = data.conditions ?? quote.conditions ?? null;
    quote.validity = data.validity ?? quote.validity ?? null;
    quote.clientComment = data.clientComment ?? quote.clientComment ?? null;
    quote.photoUrls = data.photoUrls ?? quote.photoUrls ?? [];
    quote.videoUrls = data.videoUrls ?? quote.videoUrls ?? [];
    quote.audioUrl = data.audioUrl ?? quote.audioUrl ?? null;
    quote.pdfUrl = data.pdfUrl ?? quote.pdfUrl ?? null;
    quote.status = data.status ?? quote.status ?? 'BROUILLON';

    return this.quotesRepository.save(quote);
  }

  findByJob(jobId: number): Promise<Quote[]> {
    return this.quotesRepository.find({
      where: { jobId },
      relations: ['artisan'],
      order: { createdAt: 'DESC' },
    });
  }

  findOne(id: number): Promise<Quote | null> {
    return this.quotesRepository.findOne({
      where: { id },
      relations: ['artisan', 'job'],
    });
  }

  async acceptQuote(id: number, clientId: number): Promise<Quote> {
    const quote = await this.quotesRepository.findOne({
      where: { id },
      relations: ['job', 'job.client', 'artisan'],
    });
    if (!quote) throw new NotFoundException('Devis introuvable');

    const job = quote.job;
    if (!job || !job.client) {
      throw new NotFoundException('Chantier ou client introuvable');
    }
    if (job.client.id !== clientId) {
      throw new ForbiddenException(
        "Vous n'êtes pas le client propriétaire de ce chantier.",
      );
    }

    // Marquer tous les autres devis du chantier comme refusés
    await this.quotesRepository.update(
      { jobId: job.id },
      { status: 'REFUSE' },
    );

    // Accepter ce devis
    quote.status = 'ACCEPTE';
    await this.quotesRepository.save(quote);

    // Assigner l'artisan au chantier et passer en statut TAKEN
    job.artisan = quote.artisan;
    job.artisanId = quote.artisanId;
    job.status = 'TAKEN';
    await this.jobsRepository.save(job);

    return quote;
  }
}

