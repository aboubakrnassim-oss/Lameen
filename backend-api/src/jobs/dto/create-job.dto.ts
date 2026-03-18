export class CreateJobDto {
  title: string;
  description: string;
  city: string;
  specialty: string;
  jobType: string;
  clientId: number;
  
  // Peut arriver en string ("true") via FormData ou boolean via JSON
  isUrgent: boolean | string; 
  
  // Peuvent arriver en string via FormData
  latitude?: string | number; 
  longitude?: string | number;

  photoUrls?: string[];
  videoUrls?: string[];
  audioUrl?: string;
}