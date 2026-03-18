import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  ManyToOne,
  JoinColumn,
  CreateDateColumn,
  UpdateDateColumn,
} from 'typeorm';
import { User } from '../users/user.entity';
import { Job } from '../jobs/job.entity';

@Entity()
export class Quote {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ type: 'decimal', precision: 10, scale: 2 })
  amount: number;

  @Column()
  delay: string;

  @Column({ nullable: true })
  conditions: string;

  @Column({ nullable: true })
  validity: string;

  @Column({ nullable: true })
  clientComment: string;

  @Column({
    type: 'enum',
    enum: ['BROUILLON', 'EN_ATTENTE', 'ACCEPTE', 'REFUSE'],
    default: 'BROUILLON',
  })
  status: 'BROUILLON' | 'EN_ATTENTE' | 'ACCEPTE' | 'REFUSE';

  // Médias associés au devis
  @Column('simple-array', { nullable: true })
  photoUrls: string[];

  @Column('simple-array', { nullable: true })
  videoUrls: string[];

  @Column({ nullable: true })
  audioUrl: string;

  @Column({ nullable: true })
  pdfUrl: string;

  @CreateDateColumn()
  createdAt: Date;

  @UpdateDateColumn()
  updatedAt: Date;

  // Relations
  @ManyToOne(() => Job, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'jobId' })
  job: Job;

  @Column()
  jobId: number;

  @ManyToOne(() => User, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'artisanId' })
  artisan: User;

  @Column()
  artisanId: number;
}

