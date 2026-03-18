import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Job } from './job.entity';
import { CreateJobDto } from './dto/create-job.dto';
import { UpdateJobDto } from './dto/update-job.dto';
import { User } from '../users/user.entity';

@Injectable()
export class JobsService {
  constructor(
    @InjectRepository(Job)
    private jobsRepository: Repository<Job>,
    @InjectRepository(User)
    private usersRepository: Repository<User>,
  ) {}

  async create(createJobDto: CreateJobDto): Promise<Job> {
    const { isUrgent, latitude, longitude, clientId, ...jobData } = createJobDto;

    // "Double Casting" pour forcer le type
    const job = this.jobsRepository.create(jobData as any) as unknown as Job;

    // --- SÉCURITÉ CLIENT ---
    if (!clientId) {
        throw new Error("Erreur: ID Client manquant dans la requête !");
    }
    const client = await this.usersRepository.findOne({ where: { id: +clientId } });
    if (!client) {
        throw new Error(`Erreur critique: L'utilisateur ID ${clientId} n'existe pas.`);
    }
    job.client = client;
    // ----------------------

    // GPS
    if (latitude && String(latitude) !== 'null') {
      job.latitude = parseFloat(String(latitude));
    }
    if (longitude && String(longitude) !== 'null') {
      job.longitude = parseFloat(String(longitude));
    }

    // Urgence
    if (isUrgent !== undefined) {
      job.isUrgent = String(isUrgent) === 'true';
    }

    return this.jobsRepository.save(job);
  }

  findAll(): Promise<Job[]> {
    return this.jobsRepository.find({ relations: ['client', 'artisan'] });
  }

  findByClient(clientId: number): Promise<Job[]> {
    return this.jobsRepository.find({
      where: { client: { id: clientId } },
      relations: ['client', 'artisan'], 
      order: { createdAt: 'DESC' },
    });
  }

  findAvailableForArtisan(artisanId: number): Promise<Job[]> {
    return this.jobsRepository.find({
      where: { status: 'OPEN' },
      relations: ['client'],
      order: { createdAt: 'DESC' },
    });
  }

  findArtisanHistory(artisanId: number): Promise<Job[]> {
    return this.jobsRepository.find({
      where: [
        { artisan: { id: artisanId }, status: 'TAKEN' },
        { artisan: { id: artisanId }, status: 'COMPLETED' }
      ],
      relations: ['client'],
      order: { createdAt: 'DESC' },
    });
  }

  findOne(id: number): Promise<Job | null> {
    return this.jobsRepository.findOne({ where: { id }, relations: ['client', 'artisan'] });
  }

  async update(
    id: number, 
    updateJobDto: UpdateJobDto, 
    files?: { photos?: Express.Multer.File[], video?: Express.Multer.File[], audio?: Express.Multer.File[] }
  ): Promise<Job> {
    const job = await this.jobsRepository.findOne({ where: { id } });
    if (!job) throw new Error('Chantier introuvable');
    
    const { isUrgent, ...cleanData } = updateJobDto;
    
    // --- Photos : garder l'existant + nouveaux fichiers ---
    let keptPhotos: string[] = [];
    if ((cleanData as any).keepPhotoUrls) {
      const rawKeep = (cleanData as any).keepPhotoUrls;
      keptPhotos = Array.isArray(rawKeep)
        ? rawKeep
        : rawKeep.split(',').filter(p => p.trim() !== '');
    }

    if (files && files.photos) {
      const newPhotoPaths = files.photos.map(f => f.filename);
      keptPhotos = [...keptPhotos, ...newPhotoPaths];
    }
    
    job.photoUrls = keptPhotos;

    // --- Vidéos : tableau videoUrls, concat ancien + nouveaux ---
    if (files && files.video && files.video.length > 0) {
      const existingVideos = Array.isArray(job.videoUrls) ? job.videoUrls : [];
      const newVideoPaths = files.video.map(f => f.filename);
      job.videoUrls = [...existingVideos, ...newVideoPaths];
    }

    // Audio inchangé (un seul fichier)
    if (files && files.audio && files.audio.length > 0) {
      job.audioUrl = files.audio[0].filename;
    }

    this.jobsRepository.merge(job, cleanData as any);
    
    if (isUrgent !== undefined) {
      job.isUrgent = String(isUrgent) === 'true';
    }

    return this.jobsRepository.save(job);
  }

  async acceptJob(id: number, artisanId: number): Promise<Job> {
    const job = await this.jobsRepository.findOne({ where: { id } });
    const artisan = await this.usersRepository.findOne({ where: { id: artisanId } });

    if (job && artisan) {
      job.status = 'TAKEN';
      job.artisan = artisan;
      return this.jobsRepository.save(job);
    }
    throw new Error('Erreur lors de l\'acceptation');
  }

  async withdrawJob(id: number, artisanId: number): Promise<Job> {
    const job = await this.jobsRepository.findOne({ where: { id }, relations: ['artisan'] });
    if (!job) throw new Error('Chantier introuvable');
    if (job.artisan?.id != artisanId && job.artisanId != artisanId) { 
      throw new Error('Vous ne pouvez pas vous désister d\'un chantier qui ne vous est pas attribué.');
    }
    job.status = 'OPEN';
    job.artisan = null;
    job.artisanId = null;
    return this.jobsRepository.save(job);
  }

  async rejectArtisan(id: number, clientId: number): Promise<Job> {
    const job = await this.jobsRepository.findOne({ where: { id }, relations: ['client'] });
    if (!job) throw new Error('Chantier introuvable');
    if (job.status !== 'TAKEN') throw new Error('Ce chantier n\'est pas en cours.');
    
    job.status = 'OPEN';
    job.artisan = null;
    job.artisanId = null;
    return this.jobsRepository.save(job);
  }

  // ✅ NOUVELLE MÉTHODE : CONFIRMATION PAIEMENT CASH
  async confirmCashPayment(jobId: number, amount: number): Promise<Job> {
    const job = await this.jobsRepository.findOne({ where: { id: jobId } });

    if (!job) {
      throw new NotFoundException(`Chantier #${jobId} introuvable`);
    }

    const currentPaid = Number(job.paidAmount || 0);
    const totalToPay = Number(job.totalPrice || 0);
    const newAmount = Number(amount);

    if (newAmount <= 0) {
      throw new BadRequestException("Le montant du paiement doit être supérieur à 0");
    }

    const updatedPaidAmount = currentPaid + newAmount;

    // Sécurité : Plafond de paiement par rapport au prix total (si renseigné)
    if (totalToPay > 0 && updatedPaidAmount > totalToPay) {
      throw new BadRequestException(
        `Le cumul payé (${updatedPaidAmount} DH) dépasse le prix total (${totalToPay} DH)`
      );
    }

    job.paidAmount = updatedPaidAmount;

    // Mise à jour automatique du statut de paiement
    if (totalToPay > 0 && job.paidAmount >= totalToPay) {
      job.paymentStatus = 'COMPLETED';
    } else if (job.paidAmount > 0) {
      job.paymentStatus = 'PARTIAL';
    }

    return this.jobsRepository.save(job);
  }

  async remove(id: number): Promise<void> {
    await this.jobsRepository.delete(id);
  }
}