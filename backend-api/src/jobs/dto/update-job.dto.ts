export class UpdateJobDto {
  title?: string;
  description?: string;
  city?: string;
  specialty?: string;
  jobType?: string;
  isUrgent?: boolean | string;
  photoUrls?: string[];
  videoUrls?: string[];
  audioUrl?: string;
}