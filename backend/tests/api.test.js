// End-to-end API tests against a real, throwaway MongoDB (mongodb-memory-server).
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';
import { MongoMemoryServer } from 'mongodb-memory-server';

process.env.JWT_SECRET = 'test-only-secret';
const { default: app } = await import('../src/app.js');
const { connectDB } = await import('../src/config/db.js');

let mongo, server, base;

before(async () => {
  mongo = await MongoMemoryServer.create();
  await connectDB(mongo.getUri());
  await Promise.all(Object.values(mongoose.models).map((m) => m.init())); // build unique indexes first
  server = app.listen(0);
  base = `http://127.0.0.1:${server.address().port}/api`;
});

after(async () => {
  server.closeAllConnections();
  server.close();
  await mongoose.disconnect();
  await mongo.stop();
});

async function api(method, path, { token, body, raw } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token && { authorization: `Bearer ${token}` }) },
    body: raw ?? (body === undefined ? undefined : JSON.stringify(body)),
  });
  return { status: res.status, body: await res.json() };
}

const hoursFromNow = (h) => new Date(Date.now() + h * 3600_000).toISOString();
const alice = { name: 'Alice', email: 'Alice@Example.com', password: 'alicePass123' };
const bob = { name: 'Bob', email: 'bob@example.com', password: 'bobPass1234' };
let aliceToken, bobToken, aliceId, bobId;

describe('health and routing', () => {
  test('GET /api/health reports ok and a connected database', async () => {
    const r = await api('GET', '/health');
    assert.equal(r.status, 200);
    assert.equal(r.body.data.status, 'ok');
    assert.equal(r.body.data.database, 'connected');
  });

  test('unknown route returns JSON 404', async () => {
    const r = await api('GET', '/nope');
    assert.equal(r.status, 404);
    assert.equal(r.body.success, false);
  });

  test('malformed JSON returns 400', async () => {
    const r = await api('POST', '/auth/login', { raw: '{bad json' });
    assert.equal(r.status, 400);
    assert.equal(r.body.message, 'Malformed JSON body');
  });
});

describe('auth', () => {
  test('register validates input', async () => {
    let r = await api('POST', '/auth/register', { body: {} });
    assert.equal(r.status, 400);
    assert.ok(r.body.errors.name && r.body.errors.email && r.body.errors.password);

    r = await api('POST', '/auth/register', { body: { ...alice, password: 'short' } });
    assert.equal(r.status, 400);
    assert.match(r.body.errors.password, /at least 8/);

    r = await api('POST', '/auth/register', { body: { ...alice, email: 'not-an-email' } });
    assert.equal(r.status, 400);
    assert.equal(r.body.errors.email, 'Email is invalid');
  });

  test('register creates users, normalises email, never returns the password', async () => {
    let r = await api('POST', '/auth/register', { body: alice });
    assert.equal(r.status, 201);
    assert.ok(r.body.data.token);
    assert.equal(r.body.data.user.email, 'alice@example.com');
    assert.equal(r.body.data.user.dailyCapacityMinutes, 480);
    assert.equal(r.body.data.user.password, undefined);
    assert.equal(r.body.data.user.tokenVersion, undefined);
    aliceToken = r.body.data.token;
    aliceId = r.body.data.user.id;

    r = await api('POST', '/auth/register', { body: bob });
    assert.equal(r.status, 201);
    bobToken = r.body.data.token;
    bobId = r.body.data.user.id;
  });

  test('password is stored as a bcrypt hash', async () => {
    const doc = await mongoose.connection.db.collection('users').findOne({ email: 'alice@example.com' });
    assert.match(doc.password, /^\$2[aby]\$12\$/);
    assert.notEqual(doc.password, alice.password);
  });

  test('duplicate email (any case) is rejected with 409', async () => {
    const r = await api('POST', '/auth/register', { body: { ...alice, email: 'ALICE@example.com' } });
    assert.equal(r.status, 409);
  });

  test('login succeeds only with correct credentials', async () => {
    let r = await api('POST', '/auth/login', { body: { email: 'alice@example.com', password: 'wrongPass123' } });
    assert.equal(r.status, 401);
    r = await api('POST', '/auth/login', { body: { email: 'ghost@example.com', password: 'whatever123' } });
    assert.equal(r.status, 401);
    r = await api('POST', '/auth/login', { body: { email: ' ALICE@example.com ', password: alice.password } });
    assert.equal(r.status, 200);
    assert.ok(r.body.data.token);
    assert.equal(r.body.data.user.password, undefined);
  });

  test('login rejects operator injection payloads', async () => {
    const r = await api('POST', '/auth/login', { body: { email: { $gt: '' }, password: { $gt: '' } } });
    assert.equal(r.status, 400);
  });

  test('GET /auth/me requires a valid token', async () => {
    assert.equal((await api('GET', '/auth/me')).status, 401);
    assert.equal((await api('GET', '/auth/me', { token: 'garbage' })).status, 401);
    const r = await api('GET', '/auth/me', { token: aliceToken });
    assert.equal(r.status, 200);
    assert.equal(r.body.data.user.id, aliceId);
    assert.equal(r.body.data.user.password, undefined);
  });
});

describe('tasks', () => {
  let taskId, overdueId;

  test('task routes require auth', async () => {
    assert.equal((await api('GET', '/tasks')).status, 401);
    assert.equal((await api('POST', '/tasks', { body: { title: 'x' } })).status, 401);
  });

  test('create task with all fields; owner comes from the token, not the body', async () => {
    const r = await api('POST', '/tasks', {
      token: aliceToken,
      body: {
        title: 'Write report',
        description: 'Quarterly numbers',
        priority: 'high',
        dueDate: hoursFromNow(5),
        dueTime: '17:30',
        estimatedMinutes: 90,
        category: 'Work',
        user: bobId,
      },
    });
    assert.equal(r.status, 201);
    const t = r.body.data;
    assert.equal(t.user, aliceId);
    assert.equal(t.title, 'Write report');
    assert.equal(t.priority, 'high');
    assert.equal(t.dueTime, '17:30');
    assert.equal(t.estimatedMinutes, 90);
    assert.equal(t.category, 'Work');
    assert.equal(t.status, 'pending');
    assert.equal(t.completedAt, null);
    assert.match(t.dueDate, /Z$/);
    taskId = t.id;
  });

  test('create applies defaults', async () => {
    const r = await api('POST', '/tasks', { token: aliceToken, body: { title: 'Overdue chore', dueDate: hoursFromNow(-2), category: 'Home' } });
    assert.equal(r.status, 201);
    assert.equal(r.body.data.priority, 'medium');
    assert.equal(r.body.data.estimatedMinutes, 30);
    overdueId = r.body.data.id;

    const s = await api('POST', '/tasks', { token: aliceToken, body: { title: 'Someday idea', priority: 'low' } });
    assert.equal(s.status, 201);
    assert.equal(s.body.data.dueDate, null);
  });

  test('create validates input', async () => {
    const bad = [
      [{}, 'title'],
      [{ title: 'x', priority: 'urgent' }, 'priority'],
      [{ title: 'x', dueTime: '25:00' }, 'dueTime'],
      [{ title: 'x', estimatedMinutes: -5 }, 'estimatedMinutes'],
      [{ title: 'x', estimatedMinutes: 12.5 }, 'estimatedMinutes'],
      [{ title: 'x', status: 'archived' }, 'status'],
    ];
    for (const [body, field] of bad) {
      const r = await api('POST', '/tasks', { token: aliceToken, body });
      assert.equal(r.status, 400, JSON.stringify(body));
      assert.ok(r.body.errors?.[field], `expected error on ${field}`);
    }
    for (const dueDate of ['2026-12-20', '2026-12-20T10:00:00', 'tomorrow', '2026-02-31T10:00:00Z']) {
      const r = await api('POST', '/tasks', { token: aliceToken, body: { title: 'x', dueDate } });
      assert.equal(r.status, 400, dueDate);
    }
    // An offset other than Z is accepted and normalised to UTC.
    const r = await api('POST', '/tasks', { token: aliceToken, body: { title: 'Offset', dueDate: '2030-01-01T10:00:00+05:30' } });
    assert.equal(r.status, 201);
    assert.equal(r.body.data.dueDate, '2030-01-01T04:30:00.000Z');
    await api('DELETE', `/tasks/${r.body.data.id}`, { token: aliceToken });
  });

  test('list, filter and search', async () => {
    await api('POST', '/tasks', { token: bobToken, body: { title: 'Bob private report', category: 'Work' } });
    const titles = async (qs) => {
      const r = await api('GET', `/tasks${qs}`, { token: aliceToken });
      assert.equal(r.status, 200, qs);
      assert.equal(r.body.count, r.body.data.length);
      return r.body.data.map((t) => t.title).sort();
    };

    assert.deepEqual(await titles(''), ['Overdue chore', 'Someday idea', 'Write report']);
    assert.deepEqual(await titles('?status=pending'), ['Overdue chore', 'Someday idea', 'Write report']);
    assert.deepEqual(await titles('?status=overdue'), ['Overdue chore']);
    assert.deepEqual(await titles('?status=upcoming'), ['Write report']);
    assert.deepEqual(await titles('?priority=high'), ['Write report']);
    assert.deepEqual(await titles('?category=work'), ['Write report']);
    assert.deepEqual(await titles('?q=REPORT'), ['Write report']);
    assert.deepEqual(await titles('?q=quarterly'), ['Write report']);
    assert.deepEqual(await titles('?q=.*'), []); // regex characters are escaped
    assert.deepEqual(await titles(`?from=${encodeURIComponent(hoursFromNow(-3))}&to=${encodeURIComponent(hoursFromNow(1))}`), ['Overdue chore']);
    assert.deepEqual(await titles(`?status=upcoming&to=${encodeURIComponent(hoursFromNow(1))}`), []);

    assert.equal((await api('GET', '/tasks?status=archived', { token: aliceToken })).status, 400);
    assert.equal((await api('GET', '/tasks?priority=urgent', { token: aliceToken })).status, 400);
    assert.equal((await api('GET', '/tasks?from=yesterday', { token: aliceToken })).status, 400);
    assert.equal((await api('GET', '/tasks?status=pending&status=completed', { token: aliceToken })).status, 400);
  });

  test('get one task', async () => {
    const r = await api('GET', `/tasks/${taskId}`, { token: aliceToken });
    assert.equal(r.status, 200);
    assert.equal(r.body.data.id, taskId);
    assert.equal((await api('GET', '/tasks/not-an-id', { token: aliceToken })).status, 400);
    assert.equal((await api('GET', `/tasks/${new mongoose.Types.ObjectId()}`, { token: aliceToken })).status, 404);
  });

  test('update task; ownership cannot be changed', async () => {
    const r = await api('PUT', `/tasks/${taskId}`, {
      token: aliceToken,
      body: { title: 'Write final report', estimatedMinutes: 120, dueTime: null, user: bobId },
    });
    assert.equal(r.status, 200);
    assert.equal(r.body.data.title, 'Write final report');
    assert.equal(r.body.data.estimatedMinutes, 120);
    assert.equal(r.body.data.dueTime, null);
    assert.equal(r.body.data.user, aliceId);
    assert.equal(r.body.data.priority, 'high'); // untouched fields keep their value

    const bad = await api('PUT', `/tasks/${taskId}`, { token: aliceToken, body: { title: '' } });
    assert.equal(bad.status, 400);
    assert.equal((await api('PUT', '/tasks/123', { token: aliceToken, body: { title: 'x' } })).status, 400);
  });

  test('complete and reopen', async () => {
    let r = await api('PATCH', `/tasks/${taskId}/complete`, { token: aliceToken });
    assert.equal(r.status, 200);
    assert.equal(r.body.data.status, 'completed');
    assert.ok(r.body.data.completedAt);

    const done = await api('GET', '/tasks?status=completed', { token: aliceToken });
    assert.deepEqual(done.body.data.map((t) => t.id), [taskId]);

    r = await api('PATCH', `/tasks/${taskId}/complete`, { token: aliceToken, body: { completed: false } });
    assert.equal(r.status, 200);
    assert.equal(r.body.data.status, 'pending');
    assert.equal(r.body.data.completedAt, null);

    r = await api('PATCH', `/tasks/${taskId}/complete`, { token: aliceToken, body: { completed: 'yes' } });
    assert.equal(r.status, 400);
  });

  test("a user can never read, change, complete or delete another user's task", async () => {
    const attempts = [
      ['GET', `/tasks/${taskId}`],
      ['PUT', `/tasks/${taskId}`, { title: 'hacked' }],
      ['PATCH', `/tasks/${taskId}/complete`, { completed: true }],
      ['DELETE', `/tasks/${taskId}`],
    ];
    for (const [method, path, body] of attempts) {
      const r = await api(method, path, { token: bobToken, body });
      assert.equal(r.status, 404, `${method} ${path}`);
    }
    const bobList = await api('GET', '/tasks', { token: bobToken });
    assert.deepEqual(bobList.body.data.map((t) => t.title), ['Bob private report']);
    const bobSearch = await api('GET', '/tasks?q=report', { token: bobToken });
    assert.deepEqual(bobSearch.body.data.map((t) => t.title), ['Bob private report']);

    const mine = await api('GET', `/tasks/${taskId}`, { token: aliceToken });
    assert.equal(mine.body.data.title, 'Write final report');
    assert.equal(mine.body.data.status, 'pending');
  });

  test('delete task', async () => {
    const r = await api('DELETE', `/tasks/${overdueId}`, { token: aliceToken });
    assert.equal(r.status, 200);
    assert.equal(r.body.data.id, overdueId);
    assert.equal((await api('GET', `/tasks/${overdueId}`, { token: aliceToken })).status, 404);
    assert.equal((await api('DELETE', `/tasks/${overdueId}`, { token: aliceToken })).status, 404);
  });
});

describe('profile', () => {
  test('update name, email and daily capacity', async () => {
    const r = await api('PUT', '/users/profile', {
      token: aliceToken,
      body: { name: 'Alice Smith', dailyCapacityMinutes: 360, password: 'sneaky123', email: 'alice.smith@example.com' },
    });
    assert.equal(r.status, 200);
    assert.equal(r.body.data.user.name, 'Alice Smith');
    assert.equal(r.body.data.user.email, 'alice.smith@example.com');
    assert.equal(r.body.data.user.dailyCapacityMinutes, 360);
    assert.equal(r.body.data.user.password, undefined);
    // password in the profile body is ignored
    const login = await api('POST', '/auth/login', { body: { email: 'alice.smith@example.com', password: alice.password } });
    assert.equal(login.status, 200);
  });

  test('profile validation', async () => {
    assert.equal((await api('PUT', '/users/profile', { token: aliceToken, body: {} })).status, 400);
    assert.equal((await api('PUT', '/users/profile', { token: aliceToken, body: { dailyCapacityMinutes: 2000 } })).status, 400);
    assert.equal((await api('PUT', '/users/profile', { token: aliceToken, body: { name: '' } })).status, 400);
    assert.equal((await api('PUT', '/users/profile', { token: aliceToken, body: { email: bob.email } })).status, 409);
    assert.equal((await api('PUT', '/users/profile', { body: { name: 'x' } })).status, 401);
  });

  test('change password', async () => {
    let r = await api('PUT', '/users/password', { token: aliceToken, body: { currentPassword: 'wrongPass123', newPassword: 'newAlicePass1' } });
    assert.equal(r.status, 400);
    r = await api('PUT', '/users/password', { token: aliceToken, body: { currentPassword: alice.password, newPassword: 'short' } });
    assert.equal(r.status, 400);

    r = await api('PUT', '/users/password', { token: aliceToken, body: { currentPassword: alice.password, newPassword: 'newAlicePass1' } });
    assert.equal(r.status, 200);
    const newToken = r.body.data.token;

    assert.equal((await api('GET', '/auth/me', { token: newToken })).status, 200);
    // Every token issued before the change is revoked immediately.
    assert.equal((await api('GET', '/auth/me', { token: aliceToken })).status, 401);

    const email = 'alice.smith@example.com';
    assert.equal((await api('POST', '/auth/login', { body: { email, password: alice.password } })).status, 401);
    assert.equal((await api('POST', '/auth/login', { body: { email, password: 'newAlicePass1' } })).status, 200);
  });
});
