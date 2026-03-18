import { Entity, PrimaryGeneratedColumn, Column, OneToMany, CreateDateColumn, UpdateDateColumn } from 'typeorm';
import { Job } from '../jobs/job.entity';
import { Notification } from '../notifications/notification.entity';
import { Review } from '../reviews/review.entity';

@Entity()
export class User {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ unique: true })
  email: string;

  @Column()
  password: string;

  @Column({ default: 'CLIENT' }) // 'CLIENT' ou 'ARTISAN'
  role: string;

  @Column({ nullable: true })
  fullName: string;

    // ✅ Utilisé pour l'authentification Mobile
  @Column({ nullable: true })
  phoneNumber: string; 

  @Column({ nullable: true })
  address: string;

  // --- LOCALISATION ---

  @Column({ nullable: true })
  city: string; // Ville principale (ex: celle choisie au début)

  // ✅ AJOUT : Pour stocker plusieurs villes d'intervention (Tableau simple)
  @Column("simple-array", { nullable: true })
  cities: string[]; 

  // --- COMPTE & PROFIL ---

  @Column({ default: 'INDIVIDUAL' }) 
  accountType: string; // 'INDIVIDUAL' ou 'COMPANY'

  @Column({ nullable: true })
  photoUrl: string; // Pour la photo de profil / Logo

  // ✅ AJOUT : Description de l'artisan (Qui suis-je)
  @Column({ type: 'text', nullable: true })
  description: string;

  // ✅ AJOUT : Portfolio (Liste des images/vidéos)
  @Column("simple-array", { nullable: true })
  portfolio: string[];

  // --- EXPERTISE ---

  @Column({ nullable: true })
  specialty: string; // Spécialité principale

  @Column("simple-array", { nullable: true })
  specialties: string[]; // Vos spécialités multiples (déjà existant)

  // --- DISPONIBILITE & NOTATION ---

  @Column({ default: true })
  isAvailable: boolean;

  @Column({ type: 'float', default: 0 })
  rating: number; 

  @Column({ type: 'float', default: 0 })
  globalRating: number;

  @Column({ default: 0 })
  reviewCount: number;

  // --- VÉRIFICATION ARTISAN ---

  @Column({ default: 'UNVERIFIED' }) // UNVERIFIED, PENDING, VERIFIED
  verificationStatus: string;

  @Column({ nullable: true })
  workshopAddress: string;

  // --- DOCUMENTS (URLs) ---

  @Column({ nullable: true })
  docSelfieUrl: string;

  @Column({ nullable: true })
  docCinRectoUrl: string;

  @Column({ nullable: true })
  docCinVersoUrl: string;

  @Column({ nullable: true })
  docWorkshopUrl: string;

  @Column({ nullable: true })
  docModel7Url: string;

  @Column({ nullable: true })
  docStatutesUrl: string;

  @Column({ nullable: true })
  docTaxUrl: string;

  @Column({ nullable: true })
  docHqUrl: string;

  // --- DATES ---

  @CreateDateColumn()
  createdAt: Date;

  @UpdateDateColumn()
  updatedAt: Date; 

  // --- RELATIONS ---

  @OneToMany(() => Job, (job) => job.client)
  jobs: Job[];

  @OneToMany(() => Notification, (notification) => notification.user)
  notifications: Notification[];

  @OneToMany(() => Review, (review) => review.artisan)
  reviews: Review[];
}