import type { Screen } from './PhonePreview';

export interface RadProjectSummary {
  id: string;
  name: string;
  slug: string;
  framework: string;
  themeId: string;
  primaryColor: string;
  screenCount: number;
  created_at: string;
  updated_at: string;
}

export interface RadProject extends RadProjectSummary {
  layoutId: string | null;
  screens: Screen[];
}

export interface CreateProjectPayload {
  name: string;
  framework: string;
  themeId: string;
  primaryColor: string;
  layoutId: string | null;
  screens: Screen[];
}

export interface UpdateProjectPayload {
  name?: string;
  framework?: string;
  themeId?: string;
  primaryColor?: string;
  layoutId?: string | null;
  screens?: Screen[];
}
