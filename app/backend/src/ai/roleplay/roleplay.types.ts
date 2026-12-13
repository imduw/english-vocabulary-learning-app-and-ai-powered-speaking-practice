import type { Level } from '../ai.input';

export interface TargetWord { card_id: string; word: string }
export interface RoleplayScenario {
  title: string; context: string; ai_role: string; learner_role: string;
  goal: string; talking_points: string[]; opening_approach: string;
}
export interface Correction { category: 'grammar' | 'vocabulary' | 'coherence'; original: string; suggestion: string; explanation: string }
export type Message =
  | { role: 'assistant'; message: string; at: string; correction: Correction | null; suggest_end: boolean }
  | { role: 'user'; message: string; at: string; client_message_id: string | null };

export interface Assessment { rating: 'needs_practice' | 'developing' | 'good' | 'strong'; comment: string }
export interface AiReport {
  grammar: Assessment; vocabulary: Assessment; coherence: Assessment;
  grammar_mistakes: { original: string; correction: string; explanation: string }[];
  natural_alternatives: { original: string; suggestion: string; explanation: string }[];
  encouragement: string;
  next_steps: string[];
}
export interface Report extends AiReport {
  pronunciation: { assessed: false; reason: string };
}

export interface Session {
  id: string; persona: string; scenario_details: RoleplayScenario | null;
  level: Level; target_words: TargetWord[]; messages: Message[];
  report: Report | null; status: 'active' | 'completed'; version: number;
  created_at: Date; updated_at: Date; expires_at: Date;
  /** Computed by the database clock, so application clock skew cannot matter. */
  expired: boolean;
}
