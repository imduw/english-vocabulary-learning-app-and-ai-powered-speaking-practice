import { Injectable } from '@nestjs/common';
import { PoolClient } from 'pg';
import { ApiError } from '../../common/api-error';
import { DatabaseService } from '../../database/database.service';
import { MAX_TARGET_WORDS } from './roleplay.input';
import { Message, Report, Session, TargetWord } from './roleplay.types';

const COLUMNS = `id,persona,scenario_details,level,target_words,messages,report,status,version,created_at,updated_at,expires_at,
  (status='active' AND expires_at<=clock_timestamp()) AS expired`;
const DEFAULT_TARGET_WORDS = 5;

const notFound = () => new ApiError(404, 'NOT_FOUND', 'Resource not found');

@Injectable()
export class RoleplayRepository {
  constructor(private readonly database: DatabaseService) {}

  /** Words from the caller's own live cards. RLS and the user_id filters both apply. */
  targetWords(userId: string, cardIds?: string[], deckId?: string): Promise<TargetWord[]> {
    return this.database.withUser(userId, async client => {
      await this.ensureProfile(client, userId);
      const values: unknown[] = [userId];
      let where = `c.user_id=$1 AND c.deleted_at IS NULL AND d.deleted_at IS NULL AND length(c.word)<=100`;
      if (cardIds) { values.push(cardIds); where += ` AND c.id=ANY($2::uuid[])`; }
      if (deckId) { values.push(deckId); where += ` AND c.deck_id=$2`; }
      // Cards due for review first, then the newest ones.
      const { rows } = await client.query(`SELECT c.id AS card_id, c.word FROM app.cards c
        JOIN app.decks d ON d.id=c.deck_id AND d.user_id=c.user_id
        LEFT JOIN app.review_states s ON s.card_id=c.id AND s.user_id=c.user_id
        WHERE ${where} ORDER BY s.due_at ASC NULLS LAST, c.created_at DESC, c.id
        LIMIT ${cardIds ? MAX_TARGET_WORDS : DEFAULT_TARGET_WORDS}`, values);
      // Another account's card looks exactly like a missing one.
      if (cardIds && rows.length !== cardIds.length) throw notFound();
      if (deckId && !rows.length) {
        const deck = await client.query('SELECT 1 FROM app.decks WHERE user_id=$1 AND id=$2 AND deleted_at IS NULL', [userId, deckId]);
        if (!deck.rows.length) throw notFound();
      }
      return rows as TargetWord[];
    });
  }

  create(userId: string, persona: string, scenarioDetails: object | null, level: string | null, targets: TargetWord[], messages: Message[], idleMinutes: number): Promise<Session> {
    return this.database.withUser(userId, async client => {
      const { rows } = await client.query(`INSERT INTO app.roleplay_sessions(user_id,persona,scenario_details,level,target_words,messages,expires_at)
        VALUES($1,$2,$3::jsonb,$4,$5::jsonb,$6::jsonb,clock_timestamp()+make_interval(mins => $7::int)) RETURNING ${COLUMNS}`,
        [userId, persona, scenarioDetails && JSON.stringify(scenarioDetails), level, JSON.stringify(targets), JSON.stringify(messages), idleMinutes]);
      return rows[0] as Session;
    });
  }

  get(userId: string, id: string): Promise<Session> {
    return this.database.withUser(userId, async client => {
      const { rows } = await client.query(`SELECT ${COLUMNS} FROM app.roleplay_sessions WHERE user_id=$1 AND id=$2`, [userId, id]);
      if (!rows[0]) throw notFound();
      return rows[0] as Session;
    });
  }

  delete(userId: string, id: string): Promise<void> {
    return this.database.withUser(userId, async client => {
      const { rows } = await client.query(
        'DELETE FROM app.roleplay_sessions WHERE user_id=$1 AND id=$2 RETURNING id',
        [userId, id],
      );
      if (!rows.length) throw notFound();
    });
  }

  list(userId: string, limit: number, offset: number) {
    return this.database.withUser(userId, async client => {
      const { rows } = await client.query(`SELECT ${COLUMNS} FROM app.roleplay_sessions WHERE user_id=$1
        ORDER BY created_at DESC,id LIMIT $2 OFFSET $3`, [userId, limit + 1, offset]);
      return { items: rows.slice(0, limit) as Session[], has_more: rows.length > limit };
    });
  }

  /**
   * Compare-and-swap on version: of two requests that read the same state, only
   * one can write. Returns undefined to the loser, or if the session closed.
   */
  append(userId: string, id: string, version: number, messages: Message[], idleMinutes: number): Promise<Session | undefined> {
    return this.database.withUser(userId, async client => {
      const { rows } = await client.query(`UPDATE app.roleplay_sessions SET messages=$4::jsonb, version=version+1,
        updated_at=clock_timestamp(), expires_at=clock_timestamp()+make_interval(mins => $5::int)
        WHERE user_id=$1 AND id=$2 AND version=$3 AND status='active' AND expires_at>clock_timestamp() RETURNING ${COLUMNS}`,
        [userId, id, version, JSON.stringify(messages), idleMinutes]);
      return rows[0] as Session | undefined;
    });
  }

  /** Allowed after expiry: it adds no message, only closes the session. */
  complete(userId: string, id: string, version: number, report: Report | null): Promise<Session | undefined> {
    return this.database.withUser(userId, async client => {
      const { rows } = await client.query(`UPDATE app.roleplay_sessions SET status='completed', report=$4::jsonb,
        version=version+1, updated_at=clock_timestamp()
        WHERE user_id=$1 AND id=$2 AND version=$3 AND status='active' RETURNING ${COLUMNS}`,
        [userId, id, version, report && JSON.stringify(report)]);
      return rows[0] as Session | undefined;
    });
  }

  private async ensureProfile(client: PoolClient, userId: string): Promise<void> {
    await client.query('INSERT INTO app.profiles(user_id) VALUES ($1) ON CONFLICT (user_id) DO NOTHING', [userId]);
    const { rows } = await client.query('SELECT 1 FROM app.profiles WHERE user_id=$1 AND deleted_at IS NULL', [userId]);
    if (!rows.length) throw notFound();
  }
}
