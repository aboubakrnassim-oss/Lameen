import { Entity, PrimaryGeneratedColumn, Column, ManyToOne, JoinColumn, CreateDateColumn } from 'typeorm';
import { User } from '../users/user.entity';

@Entity()
export class Job {
  @PrimaryGeneratedColumn()
  id: number;

  @Column()
  title: string;

  @Column()
  description: string;

  @Column({ default: 'DEVIS' }) 
  jobType: string;

  @Column({ nullable: true })
  specialty: string;

  @Column()
  city: string;

  @Column({ default: 'OPEN' })
  status: string;

  @Column({ default: false })
  isUrgent: boolean;

  @Column({ type: 'float', nullable: true })
  latitude: number;

  @Column({ type: 'float', nullable: true })
  longitude: number;

  @Column("simple-array", { nullable: true })
  photoUrls: string[]; 

  @Column("simple-array", { nullable: true })
  videoUrls: string[];

  @Column({ nullable: true })
  audioUrl: string;

  @Column({ nullable: true })
  price: string;

  // --- 💰 NOUVEAUX CHAMPS POUR LA SÉCURISATION DES PAIEMENTS ---
  
  @Column({ type: 'decimal', precision: 10, scale: 2, default: 0 })
  totalPrice: number; // Montant total convenu (ex: 5000.00 DH)

  @Column({ type: 'decimal', precision: 10, scale: 2, default: 0 })
  paidAmount: number; // Cumul des montants déjà versés et scannés via QR

  @Column({ type: 'decimal', precision: 10, scale: 2, default: 0 })
  advanceAmount: number; // Montant de l'avance spécifiée dans le devis

  @Column({ default: 'PENDING' })
  paymentStatus: string; // PENDING, PARTIAL, COMPLETED

  // -----------------------------------------------------------

  @CreateDateColumn()
  createdAt: Date;

  @ManyToOne(() => User, (user) => user.jobs, { nullable: true })
  client: User;

  @ManyToOne(() => User, { nullable: true })
  @JoinColumn({ name: 'artisanId' })
  artisan: User | null;

  @Column({ nullable: true })
  artisanId: number | null;

  @Column({
    type: 'enum',
    enum: ['ARTISAN', 'CLIENT'],
    default: 'ARTISAN' 
  })
  materialsProvidedBy: string; 
}