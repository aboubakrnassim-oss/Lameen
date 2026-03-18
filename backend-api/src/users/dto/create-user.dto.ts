// src/users/dto/create-user.dto.ts
export class CreateUserDto {
  phoneNumber: string;
  password?: string;
  fullName: string;
  role: string; // 'CLIENT' | 'ARTISAN'
  accountType?: string; // 'INDIVIDUAL' | 'COMPANY'
  
  city?: string;
  cities?: string[]; // Pour les artisans
  specialties?: string[]; // Pour les artisans
}