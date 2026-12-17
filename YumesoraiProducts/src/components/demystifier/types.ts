export interface GraphNode {
  id: string;
  label: string;
  type: 'program' | 'copybook' | 'table' | 'job' | 'screen';
  /** Source file path (static analysis); identifies the exact file for this node. */
  path?: string;
  domain: string;
  color: string;
  risk: number;
  dead?: boolean;
  loc: number;
  fanIn: number;
  fanOut: number;
  x?: number;
  y?: number;
}

export interface GraphEdge {
  source: string;
  target: string;
  type: 'call' | 'copy' | 'data' | 'job' | 'screen';
}

export interface Domain {
  id: string;
  name: string;
  color: string;
  prefix: string;
}

export interface GraphData {
  nodes: GraphNode[];
  edges: GraphEdge[];
  domains: Domain[];
  metadata: {
    repo: string;
    nodeCount: number;
    edgeCount: number;
  };
}

export interface CoverageData {
  total_files: number;
  covered_files: number;
  coverage_pct: number;
  missing_files: { path: string; name: string; expected_type: string }[];
  extra_nodes: { id: string; type: string }[];
  by_type: Record<string, { total: number; covered: number; pct: number }>;
  /** Every file in the repository, scanned or not. */
  repo_total_files?: number;
  /** Repository files not scanned (data, docs, images, ...), with counts per reason. */
  excluded_files?: number;
  excluded_by_reason?: Record<string, number>;
  /** How much of the repository the LLM saw (its prompt has a size budget). */
  llm_input?: { files_sent: number; files_total: number; partial: boolean; char_budget: number; analysis_mode: string };
}

export const DOMAINS: Domain[] = [
  { id: 'ACT', name: 'Accounts', color: '#6ee7a0', prefix: 'ACCT' },
  { id: 'PAY', name: 'Payments', color: '#81b4ff', prefix: 'PAY' },
  { id: 'CUS', name: 'Customer', color: '#ff8ac5', prefix: 'CUST' },
  { id: 'BIL', name: 'Billing', color: '#ffd24d', prefix: 'BILL' },
  { id: 'RPT', name: 'Reporting', color: '#bea4ff', prefix: 'RPT' },
  { id: 'BAT', name: 'Batch/Infra', color: '#45e8f8', prefix: 'BAT' },
];

export const EDGE_TYPES: Record<string, { label: string; color: string }> = {
  call: { label: 'CALL / PERFORM', color: '#f97316' },
  copy: { label: 'COPY (copybook)', color: '#8b93a6' },
  data: { label: 'Data / DB access', color: '#22d3ee' },
  job: { label: 'JCL job step', color: '#a78bfa' },
  screen: { label: 'Screen flow', color: '#f472b6' },
};

export const NODE_TYPES: Record<string, { label: string; glyph: string }> = {
  program: { label: 'Program', glyph: '\u25CF' },
  copybook: { label: 'Copybook', glyph: '\u25C6' },
  table: { label: 'Data file / table', glyph: '\u25AC' },
  job: { label: 'JCL job', glyph: '\u25A0' },
  screen: { label: 'CICS screen', glyph: '\u25AD' },
};

export type ArchLayer = 'frontend' | 'backend' | 'scheduler';

export const ARCH_LAYERS: Record<ArchLayer, {
  label: string;
  color: string;
  bgColor: string;
  icon: string;
  description: string;
}> = {
  frontend: {
    label: 'Frontend',
    color: '#f472b6',
    bgColor: '#f472b612',
    icon: '\u25AD',
    description: 'CICS screens & online programs',
  },
  backend: {
    label: 'Backend',
    color: '#60a5fa',
    bgColor: '#60a5fa12',
    icon: '\u25CF',
    description: 'Programs, copybooks & data stores',
  },
  scheduler: {
    label: 'Scheduler',
    color: '#a78bfa',
    bgColor: '#a78bfa12',
    icon: '\u25A0',
    description: 'JCL jobs & batch infrastructure',
  },
};
