export interface ApiResponse<T> {
  success: boolean;
  message: string;
  data: T;
}

export interface ApiErrorDetail {
  field: string;
  message: string;
}

export interface ApiErrorBody {
  code: string;
  details: ApiErrorDetail[];
}

export interface ApiErrorResponse {
  success: false;
  message: string;
  error: ApiErrorBody;
}

export interface PaginationMeta {
  page: number;
  per_page: number;
  total_items: number;
  total_pages: number;
}

export interface PaginatedData<T> {
  items: T[];
  meta: PaginationMeta;
}

export type VerificationStatus = 'PENDING' | 'VERIFIED' | 'REJECTED';
export type AvailabilityStatus = 'OFFLINE' | 'ACTIVE' | 'PAUSED';
export type ReportStatus = 'PENDING' | 'REVIEWED' | 'RESOLVED' | 'REJECTED';
export type ReportCategory =
  | 'FAKE_VENDOR'
  | 'INCORRECT_LOCATION'
  | 'INAPPROPRIATE_CONTENT'
  | 'FRAUD'
  | 'OTHER';
export type WaitRequestStatus =
  | 'PENDING'
  | 'ACCEPTED'
  | 'REJECTED'
  | 'CANCELLED'
  | 'EXPIRED'
  | 'COMPLETED';

export interface UserProfile {
  id: string;
  name: string;
  email: string;
  phone_number: string | null;
  profile_image: string | null;
  roles: string[];
  created_at: string;
  updated_at: string;
}

export interface AuthResponse {
  user: UserProfile;
  access_token: string;
  refresh_token: string;
  token_type: string;
  expires_in: number;
}

export interface AdminRecentWaitRequest {
  id: string;
  buyer_name: string;
  vendor_id: string;
  vendor_business_name: string;
  status: WaitRequestStatus;
  note: string | null;
  created_at: string;
}

export interface AdminVendor {
  id: string;
  user_id: string;
  owner_name: string;
  owner_email: string;
  category_id: string;
  category_name: string;
  business_name: string;
  description: string | null;
  profile_image: string | null;
  phone_number: string | null;
  verification_status: VerificationStatus;
  verification_note: string | null;
  availability_status: AvailabilityStatus;
  average_rating: number | null;
  total_reviews: number;
  created_at: string;
  updated_at: string;
}

export interface AdminReport {
  id: string;
  reporter_id: string;
  reporter_name: string;
  reporter_email: string;
  vendor_id: string;
  vendor_business_name: string;
  category: ReportCategory;
  description: string;
  status: ReportStatus;
  admin_note: string | null;
  created_at: string;
  updated_at: string;
}

export interface AdminOverview {
  total_users: number;
  active_users: number;
  suspended_users: number;
  total_vendors: number;
  pending_vendors: number;
  verified_vendors: number;
  rejected_vendors: number;
  active_selling_vendors: number;
  total_categories: number;
  active_categories: number;
  total_wait_requests: number;
  pending_wait_requests: number;
  completed_wait_requests: number;
  total_reviews: number;
  average_rating: number | null;
  total_reports: number;
  pending_reports: number;
  recent_wait_requests: AdminRecentWaitRequest[];
  recent_pending_vendors: AdminVendor[];
  recent_pending_reports: AdminReport[];
}

export interface AdminUser {
  id: string;
  name: string;
  email: string;
  phone_number: string | null;
  profile_image: string | null;
  is_active: boolean;
  roles: string[];
  vendor_id: string | null;
  vendor_business_name: string | null;
  created_at: string;
  updated_at: string;
}

export interface AdminCategory {
  id: string;
  name: string;
  slug: string;
  description: string | null;
  icon: string | null;
  is_active: boolean;
  vendor_count: number;
  created_at: string;
}

export interface AdminReview {
  id: string;
  vendor_id: string;
  vendor_business_name: string;
  user_id: string;
  user_name: string;
  user_email: string;
  wait_request_id: string;
  rating: number;
  comment: string | null;
  created_at: string;
}
