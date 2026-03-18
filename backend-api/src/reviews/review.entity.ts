import { Entity, PrimaryGeneratedColumn, Column, ManyToOne, JoinColumn, CreateDateColumn, OneToOne } from 'typeorm';
import { User } from '../users/user.entity';
import { Job } from '../jobs/job.entity';

@Entity()
export class Review {
  @PrimaryGeneratedColumn()
  id: number;

  // --- Notes Détaillées ---
  @Column({ type: 'float' })
  quality: number;

  @Column({ type: 'float' })
  cleanliness: number;

  @Column({ type: 'float' })
  deadlines: number;

  @Column({ type: 'float' })
  behavior: number;

  @Column({ type: 'float' })
  averageRating: number; // La moyenne calculée

  @Column({ nullable: true })
  comment: string;

  @CreateDateColumn()
  createdAt: Date;

  // --- Relations ---

  // L'artisan noté
  @ManyToOne(() => User, (user) => user.reviews, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'artisanId' })
  artisan: User;

  @Column()
  artisanId: number;

  // Le client qui note
  @ManyToOne(() => User, { nullable: true })
  @JoinColumn({ name: 'clientId' })
  client: User;

  @Column({ nullable: true })
  clientId: number;

  // Le Job concerné (Un job = Un avis)
  @OneToOne(() => Job, { nullable: true })
  @JoinColumn({ name: 'jobId' })
  job: Job;

  @Column({ nullable: true })
  jobId: number;
}