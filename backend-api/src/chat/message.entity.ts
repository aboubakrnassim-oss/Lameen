import { 
  Entity, 
  PrimaryGeneratedColumn, 
  Column, 
  CreateDateColumn, 
  ManyToOne 
} from 'typeorm';
import { User } from '../users/user.entity';

@Entity('messages')
export class Message {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ nullable: true })
  content: string;

  @Column({ default: 'text' }) 
  type: 'text' | 'image' | 'video' | 'audio';

  @Column({ nullable: true })
  mediaUrl: string;

  @ManyToOne(() => User)
  sender: User;

  @ManyToOne(() => User)
  receiver: User;

  @Column({ nullable: true })
  jobId: number; // Lie la discussion à un chantier spécifique pour la traçabilité

  @CreateDateColumn()
  createdAt: Date;

  @Column({ default: false })
  isRead: boolean; // ✅ Corrigé : 'boolean' au lieu de 'bool'
}