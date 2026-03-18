import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn } from 'typeorm';

@Entity('ads')
export class Ad {
  @PrimaryGeneratedColumn()
  id: number;

  @Column()
  title: string;

  @Column()
  imageUrl: string;

  @Column({ nullable: true })
  link: string; // Lien vers le site de l'annonceur ou WhatsApp

  // --- LOGIQUE DE CIBLAGE ---
  
  @Column({ default: 'ALL' }) 
  targetRole: string; // 'ARTISAN', 'CLIENT', ou 'ALL'

  @Column({ nullable: true })
  targetSpecialty: string; // 'Plomberie', 'Électricité', etc.

  @Column({ default: 'GENERAL' })
  adType: string; // 'GENERAL' (accueil), 'CONTEXTUAL' (lié à un chantier)

  @CreateDateColumn()
  createdAt: Date;
}