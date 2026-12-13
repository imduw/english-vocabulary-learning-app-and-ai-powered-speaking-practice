import { invalid, object, uuid } from '../../learning/learning-input';
import { Level, level, message } from '../ai.input';
import { isPersona, PersonaId } from './personas';
import { RoleplayScenario } from './roleplay.types';

export const MAX_TARGET_WORDS = 10;

function boundedText(value: unknown, max: number, label: string): string {
  if (typeof value !== 'string') throw invalid(`Invalid ${label}`);
  const result = value.normalize('NFC').replace(/(?![\n\t])[\p{Cc}\p{Cf}]/gu, '').trim();
  if (!result || result.length > max) throw invalid(`Invalid ${label}`);
  return result;
}

function scenario(value: unknown): RoleplayScenario {
  const input = object(value);
  const allowed = ['title', 'context', 'ai_role', 'learner_role', 'goal', 'talking_points', 'opening_approach'];
  if (Object.keys(input).some(key => !allowed.includes(key))) throw invalid('Unknown scenario fields');
  if (!Array.isArray(input.talking_points) || input.talking_points.length < 2 || input.talking_points.length > 6) {
    throw invalid('Scenario must include 2 to 6 talking points');
  }
  return {
    title: boundedText(input.title, 50, 'scenario title'),
    context: boundedText(input.context, 700, 'scenario context'),
    ai_role: boundedText(input.ai_role, 100, 'AI role'),
    learner_role: boundedText(input.learner_role, 100, 'learner role'),
    goal: boundedText(input.goal, 400, 'scenario goal'),
    talking_points: input.talking_points.map(point => boundedText(point, 120, 'talking point')),
    opening_approach: boundedText(input.opening_approach, 500, 'opening approach'),
  };
}

export function scenarioGenerationInput(value: unknown) {
  const input = body(value, ['description', 'level']);
  return {
    description: boundedText(input.description, 600, 'scenario description'),
    level: level(input.level),
  };
}

function body(value: unknown, allowed: string[]): Record<string, unknown> {
  const input = object(value);
  if (Object.keys(input).some(key => !allowed.includes(key))) throw invalid('Unknown or server-owned fields');
  return input;
}

export function createInput(value: unknown) {
  const input = body(value, ['persona', 'level', 'card_ids', 'deck_id', 'description', 'scenario']);
  const legacy = input.persona !== undefined;
  if (legacy === (input.scenario !== undefined || input.description !== undefined)) {
    throw invalid('Send either a legacy persona or a generated scenario');
  }
  if (legacy && !isPersona(input.persona)) throw invalid('Unknown persona');
  const scenarioDetails = legacy ? null : scenario(input.scenario);
  const description = legacy ? null : boundedText(input.description, 600, 'scenario description');
  let cardIds: string[] | undefined;
  if (input.card_ids !== undefined) {
    if (!Array.isArray(input.card_ids) || input.card_ids.length > MAX_TARGET_WORDS) throw invalid(`card_ids is limited to ${MAX_TARGET_WORDS} cards`);
    cardIds = [...new Set(input.card_ids.map(id => uuid(id)))];
  }
  const deckId = input.deck_id === undefined ? undefined : uuid(input.deck_id);
  if (cardIds && deckId) throw invalid('Send card_ids or deck_id, not both');
  return {
    persona: legacy ? input.persona as PersonaId : scenarioDetails!.title,
    scenario: scenarioDetails,
    description,
    level: level(input.level) as Level,
    cardIds,
    deckId,
  };
}

export function messageInput(value: unknown) {
  const input = body(value, ['message', 'client_message_id']);
  return {
    message: message(input.message),
    client_message_id: input.client_message_id === undefined ? null : uuid(input.client_message_id),
  };
}

export function pageInput(query: unknown) {
  const input = body(query, ['limit', 'offset']);
  const number = (value: unknown, fallback: number, min: number, max: number) => {
    if (value === undefined) return fallback;
    const result = typeof value === 'string' && /^\d{1,6}$/.test(value) ? Number(value) : NaN;
    if (!(result >= min && result <= max)) throw invalid('Invalid pagination');
    return result;
  };
  return { limit: number(input.limit, 20, 1, 50), offset: number(input.offset, 0, 0, 100000) };
}
