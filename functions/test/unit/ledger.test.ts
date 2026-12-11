// The ledger's pure parts (#182, SPEC LEDGER-1..LEDGER-6): which writes
// move the balance, a line's receipts, the dues line's ID, orphan
// receipts, a new season's Starting balance, and receipts in Media.
import { describe, expect, it } from 'vitest';
import {
  duesLineId,
  movesBalance,
  orphanReceiptFiles,
  receiptPaths,
  SetLedgerAccessInput,
  startingBalanceLine,
} from '../../src/ledger/service.js';
import { classifyMediaPath } from '../../src/teams/media.js';

describe('movesBalance', () => {
  const line = { groupId: 'g', direction: 'moneyIn', amountCents: 500, removedAt: null };

  it('a line added or deleted moves it', () => {
    expect(movesBalance(undefined, line)).toBe(true);
    expect(movesBalance(line, undefined)).toBe(true);
  });

  it('a new amount or direction, or a line removed, moves it', () => {
    expect(movesBalance(line, { ...line, amountCents: 600 })).toBe(true);
    expect(movesBalance(line, { ...line, direction: 'moneyOut' })).toBe(true);
    expect(movesBalance(line, { ...line, removedAt: new Date() })).toBe(true);
  });

  it("a new title, note, or receipt doesn't", () => {
    expect(movesBalance(line, { ...line, receipts: [{ path: 'x' }] })).toBe(false);
    expect(movesBalance({ ...line, removedAt: new Date(1) }, { ...line, removedAt: new Date(2) })).toBe(false);
  });
});

describe('receipts', () => {
  it("reads a line's receipt paths, skipping anything that isn't one", () => {
    expect(receiptPaths({ receipts: [{ path: 'a' }, { path: 3 }, {}, { path: 'b' }] })).toEqual(['a', 'b']);
    expect(receiptPaths(undefined)).toEqual([]);
    expect(receiptPaths({})).toEqual([]);
  });

  it('finds orphans: older than the cutoff and listed by no line', () => {
    const cutoff = Date.parse('2026-12-01T00:00:00Z');
    const files = [
      { name: 'groups/g/ledger/l1/a.jpg', timeCreated: '2026-11-30T00:00:00Z' },
      { name: 'groups/g/ledger/l1/b.jpg', timeCreated: '2026-11-30T00:00:00Z' },
      { name: 'groups/g/ledger/l2/c.jpg', timeCreated: '2026-12-02T00:00:00Z' },
      { name: 'groups/g/documents/d1/a.pdf', timeCreated: '2026-11-01T00:00:00Z' },
      { name: 'groups/g/ledger/l3/d.jpg' },
    ];
    expect(orphanReceiptFiles('g', files, new Set(['groups/g/ledger/l1/a.jpg']), cutoff)).toEqual([
      'groups/g/ledger/l1/b.jpg',
    ]);
  });

  it('Media knows a receipt and its line, and nothing deeper', () => {
    expect(classifyMediaPath('g', 'groups/g/ledger/l1/a.jpg')).toEqual({ kind: 'receipt', entryId: 'l1' });
    expect(classifyMediaPath('g', 'groups/g/ledger/__x__/a.jpg')).toEqual({ kind: 'receipt' });
    expect(classifyMediaPath('g', 'groups/g/ledger/l1/x/a.jpg')).toEqual({ kind: 'other' });
  });
});

describe('the dues line (Add to ledger)', () => {
  it("is named by its charge and payment, as the rules check", () => {
    expect(duesLineId('d1_emma', 'AbC123')).toBe('due_d1_emma_AbC123');
  });
});

describe('setLedgerAccess input', () => {
  it('takes Read, Read and write, or none', () => {
    for (const level of ['read', 'readWrite', null]) {
      expect(SetLedgerAccessInput.safeParse({ groupId: 'g', uid: 'u', level }).success).toBe(true);
    }
    expect(SetLedgerAccessInput.safeParse({ groupId: 'g', uid: 'u', level: 'admin' }).success).toBe(false);
    expect(SetLedgerAccessInput.safeParse({ groupId: 'g', uid: 'a_b', level: 'read' }).success).toBe(false);
    expect(SetLedgerAccessInput.safeParse({ groupId: 'g', uid: 'u' }).success).toBe(false);
  });
});

describe('startingBalanceLine (a new season, LEDGER-6)', () => {
  it('carries money in for a balance above zero, and out below', () => {
    expect(startingBalanceLine('g2', 4500, '2027-01-05', 'alice')).toMatchObject({
      groupId: 'g2',
      direction: 'moneyIn',
      amountCents: 4500,
      occurredOn: '2027-01-05',
      category: 'startingBalance',
      source: 'manual',
      removedAt: null,
      createdBy: 'alice',
      receipts: [],
      method: null,
    });
    expect(startingBalanceLine('g2', -1200, '2027-01-05', 'alice')).toMatchObject({
      direction: 'moneyOut',
      amountCents: 1200,
    });
  });

  it('is nothing for a zero balance, and never more than a line can hold', () => {
    expect(startingBalanceLine('g2', 0, '2027-01-05', 'alice')).toBeNull();
    expect(startingBalanceLine('g2', 20_000_000, '2027-01-05', 'alice')?.amountCents).toBe(10_000_000);
  });
});
