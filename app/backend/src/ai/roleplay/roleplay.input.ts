import { invalid, object, uuid } from '../../learning/learning-input';
import { Level, level, message } from '../ai.input';
import { isPersona, PersonaId } from './personas';

export const MAX_TARGET_WORDS = 10;

function body(value: unknown, allowed: string[]): Record<string, unknown> {
  const input = object(value);
  if (Object.keys(input).some(key => !allowed.includes(key))) throw invalid('Unknown or server-owned fields');
  return input;
}

export function createInput(value: unknown) {
  const input = body(value, ['persona', 'level', 'card_ids', 'deck_id']);
  if (!isPersona(input.persona)) throw invalid('Unknown persona');
  let cardIds: string[] | undefined;
  if (input.card_ids !== undefined) {
    if (!Array.isArray(input.card_ids) || input.card_ids.length > MAX_TARGET_WORDS) throw invalid(`card_ids is limited to ${MAX_TARGET_WORDS} cards`);
    cardIds = [...new Set(input.card_ids.map(id => uuid(id)))];
  }
  const deckId = input.deck_id === undefined ? undefined : uuid(input.deck_id);
  if (cardIds && deckId) throw invalid('Send card_ids or deck_id, not both');
  return { persona: input.persona as PersonaId, level: level(input.level) as Level, cardIds, deckId };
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
