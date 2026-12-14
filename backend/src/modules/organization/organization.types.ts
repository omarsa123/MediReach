export interface UpdateOrganizationInput {
  organizationName?: string;
  organizerType?: "Clinic" | "Hospital" | "Lab" | "PhysiotherapyCenter";
  description?: string;
  address?: string;
  latitude?: number | null;
  longitude?: number | null;
  licenseDocumentUrl?: string;
  logoUrl?: string;
  // sub-type specific
  specialization?: string; // Clinic
  offersAmbulanceService?: boolean; // Hospital
  offersHomeSampleCollection?: boolean; // Lab
  offersHomeService?: boolean; // PhysiotherapyCenter
}

export interface CreateOrganizerServiceInput {
  serviceId: number;
  price: number;
  durationMinutes: number;
  details?: string | null;
  isActive?: boolean;
}

export interface UpdateOrganizerServiceInput {
  price?: number;
  durationMinutes?: number;
  details?: string | null;
  isActive?: boolean;
}

export interface CreateDepartmentInput {
  name: string;
  description?: string | null;
}

export interface CreateAmbulanceInput {
  plateNumber: string;
  status?: "Available" | "OnTrip" | "Maintenance";
}
