import { 
  Injectable, 
  NotFoundException, 
  UnauthorizedException, 
  ConflictException 
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { User } from './user.entity';
import * as fs from 'fs'; 
import * as path from 'path'; 

@Injectable()
export class UsersService {
  private otpStorage = new Map<string, string>();

  constructor(
    @InjectRepository(User)
    private usersRepository: Repository<User>,
  ) {}

  // ✅ AJOUTÉ : Méthode create demandée par le Controller
  async create(userData: any) {
    const newUser = this.usersRepository.create(userData);
    return this.usersRepository.save(newUser);
  }

  // --- 1. Inscription Mobile ---
  async signupMobile(data: any, photo: Express.Multer.File) {
    // On accepte phoneNumber OU email comme identifiant mobile
    const phoneNumber = data.phoneNumber || data.email;

    const existingUser = phoneNumber
      ? await this.usersRepository.findOneBy({ phoneNumber })
      : null;
    if (existingUser) {
      throw new ConflictException('Ce numéro de téléphone est déjà inscrit.');
    }

    const newUser = this.usersRepository.create({
      fullName: data.fullName,
      phoneNumber: phoneNumber,
      email: data.email || null,
      password: data.password, 
      role: data.role || 'CLIENT',
      accountType: data.accountType || 'INDIVIDUAL',
      city: data.city,
      cities: data.cities, 
      specialty: data.specialty,
      specialties: data.specialties, 
      photoUrl: photo ? photo.filename : undefined,
      verificationStatus: 'UNVERIFIED', 
    });

    const savedUser = await this.usersRepository.save(newUser);

    const otpCode = (phoneNumber === '0661635994' || phoneNumber === '0600000000') 
      ? '123456' 
      : Math.floor(100000 + Math.random() * 900000).toString();

    this.otpStorage.set(phoneNumber, otpCode);
    console.log(`[OTP-SERVICE] Code pour ${phoneNumber} : ${otpCode}`);

    return { 
      message: 'User created, waiting for OTP', 
      userId: savedUser.id 
    };
  }

  // --- 2. Vérification OTP ---
  async verifyOtp(phoneNumber: string, code: string) {
    const storedOtp = this.otpStorage.get(phoneNumber);

    if (!storedOtp || storedOtp !== code) {
      throw new UnauthorizedException('Code OTP invalide ou expiré');
    }

    this.otpStorage.delete(phoneNumber);

    const user = await this.usersRepository.findOneBy({ phoneNumber });
    if (!user) {
      throw new NotFoundException('Utilisateur introuvable');
    }

    const { password, ...result } = user;
    
    return {
      access_token: `mock_token_${user.id}_${Date.now()}`, 
      user: result,
    };
  }

  // --- 3. Connexion ---
  async login(phoneNumber: string, pass: string) {
    const user = await this.usersRepository.findOneBy({ phoneNumber }); 
    if (user && user.password === pass) {
      const { password, ...result } = user;
      return {
        access_token: `mock_token_${user.id}_${Date.now()}`,
        user: result
      };
    }
    throw new UnauthorizedException('Identifiants incorrects');
  }

  findAll() { return this.usersRepository.find(); }

  findOne(id: number) { return this.usersRepository.findOneBy({ id }); }

  async update(id: number, updateData: any) {
    await this.usersRepository.update(id, updateData);
    return this.findOne(id);
  }

  // --- PORTFOLIO & VÉRIFICATION ---
  
  async addToPortfolio(userId: number, filename: string) {
    const user = await this.findOne(userId);
    if (!user) throw new NotFoundException('Utilisateur non trouvé');
    if (!user.portfolio) user.portfolio = [];
    user.portfolio.push(filename);
    return this.usersRepository.save(user);
  }

  async removeFromPortfolio(userId: number, filename: string) {
    const user = await this.findOne(userId);
    if (!user) throw new NotFoundException('Utilisateur non trouvé');
    if (!user.portfolio || !user.portfolio.includes(filename)) {
      throw new NotFoundException('Fichier non trouvé');
    }
    user.portfolio = user.portfolio.filter(item => item !== filename);
    await this.usersRepository.save(user);
    const filePath = path.join(process.cwd(), 'uploads', 'portfolio', filename);
    if (fs.existsSync(filePath)) {
      try { fs.unlinkSync(filePath); } catch (e) { console.error(e); }
    }
    return { message: 'Supprimé', remainingFiles: user.portfolio };
  }

  async verifyRequest(userId: string, address: string, files: any) {
    const user = await this.usersRepository.findOneBy({ id: +userId });
    if (!user) throw new Error('Utilisateur non trouvé');
    user.workshopAddress = address;
    user.verificationStatus = 'PENDING';
    const getFile = (arr) => arr ? arr[0].filename : undefined;
    if (files.docSelfie) user.docSelfieUrl = getFile(files.docSelfie);
    if (files.docCinRecto) user.docCinRectoUrl = getFile(files.docCinRecto);
    if (files.docCinVerso) user.docCinVersoUrl = getFile(files.docCinVerso);
    if (files.docWorkshop) user.docWorkshopUrl = getFile(files.docWorkshop);
    return this.usersRepository.save(user);
  }

  findPending() {
    return this.usersRepository.findBy({ verificationStatus: 'PENDING' });
  }

  async approveUser(id: number) {
    const user = await this.findOne(id);
    if (!user) throw new Error('Utilisateur introuvable');
    user.verificationStatus = 'VERIFIED';
    return this.usersRepository.save(user);
  }

  // ⚠️ DEV UNIQUEMENT : RESET COMPLET DES UTILISATEURS & DONNÉES LIÉES
  async deleteAllDev() {
    await this.usersRepository.query(
      'TRUNCATE TABLE "review","job","notification","user" RESTART IDENTITY CASCADE;',
    );
    return { message: 'Tous les utilisateurs et données liées ont été supprimés (DEV).' };
  }
}