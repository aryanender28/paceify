// Password reset flow against a throwaway MongoDB; outgoing mail is captured, not sent.
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';
import { MongoMemoryServer } from 'mongodb-memory-server';

process.env.JWT_SECRET = 'test-only-secret';
const { default: app } = await import('../src/app.js');
const { connectDB } = await import('../src/config/db.js');
const { mailer } = await import('../src/utils/mailer.js');
const { default: User } = await import('../src/models/User.js');

let mongo, server, base;
let outbox = [];
let waiters = [];

before(async () => {
  mongo = await MongoMemoryServer.create();
  await connectDB(mongo.getUri());
  await Promise.all(Object.values(mongoose.models).map((m) => m.init()));
  server = app.listen(0);
  base = `http://127.0.0.1:${server.address().port}/api`;
  mailer.send = async (message) => {
    outbox.push(message);
    waiters.shift()?.(message);
  };
});

after(async () => {
  server.closeAllConnections();
  server.close();
  await mongoose.disconnect();
  await mongo.stop();
});

beforeEach(() => {
  outbox = [];
  waiters = [];
});

async function api(method, path, { token, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token && { authorization: `Bearer ${token}` }) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, body: await res.json() };
}

const nextMail = () => new Promise((resolve) => waiters.push(resolve));
const settle = () => new Promise((r) => setTimeout(r, 150)); // lets background work finish
const codeFrom = (mail) => mail.text.match(/code is: ([A-Z0-9]{4}-[A-Z0-9]{4})/)[1];
const resetFields = (email) =>
  User.findOne({ email }).select('+resetCodeHash +resetCodeExpires +resetCodeAttempts').lean();

let n = 0;
async function newAccount(password = 'origPass123') {
  const email = `reset${++n}@example.com`;
  const r = await api('POST', '/auth/register', { body: { name: 'Riley Reset', email, password } });
  assert.equal(r.status, 201);
  return { email, password, token: r.body.data.token };
}

async function requestCode(email) {
  const mail = nextMail();
  const r = await api('POST', '/auth/forgot-password', { body: { email } });
  assert.equal(r.status, 200);
  return codeFrom(await mail);
}

// Makes the cooldown think the last code was issued over a minute ago.
const ageCode = (email) =>
  User.updateOne({ email }, { resetCodeExpires: new Date(Date.now() + 13 * 60 * 1000) });

describe('POST /auth/forgot-password', () => {
  test('answers identically for registered and unknown emails', async () => {
    const { email } = await newAccount();
    const mail = nextMail();
    const known = await api('POST', '/auth/forgot-password', { body: { email: email.toUpperCase() } });
    const unknown = await api('POST', '/auth/forgot-password', { body: { email: 'nobody@example.com' } });
    assert.equal(known.status, 200);
    assert.deepEqual(known, unknown);

    const sent = await mail;
    assert.equal(sent.to, email);
    await settle();
    assert.equal(outbox.length, 1, 'no mail for the unknown address');
  });

  test('stores only a hash of the code, with a 15 minute expiry', async () => {
    const { email } = await newAccount();
    const code = await requestCode(email);
    const doc = await resetFields(email);
    assert.match(doc.resetCodeHash, /^[a-f0-9]{64}$/);
    assert.ok(!doc.resetCodeHash.includes(code.replace('-', '')));
    assert.equal(doc.resetCodeAttempts, 0);
    const ttl = doc.resetCodeExpires.getTime() - Date.now();
    assert.ok(ttl > 14 * 60 * 1000 && ttl <= 15 * 60 * 1000);
  });

  test('never exposes reset fields through the API', async () => {
    const { email, token } = await newAccount();
    await requestCode(email);
    const me = await api('GET', '/auth/me', { token });
    for (const key of ['resetCodeHash', 'resetCodeExpires', 'resetCodeAttempts', 'password', 'tokenVersion']) {
      assert.equal(key in me.body.data.user, false, key);
    }
  });

  test('sends at most one code a minute per account', async () => {
    const { email } = await newAccount();
    await requestCode(email);
    const before = (await resetFields(email)).resetCodeHash;
    const again = await api('POST', '/auth/forgot-password', { body: { email } });
    assert.equal(again.status, 200);
    await settle();
    assert.equal(outbox.length, 1);
    assert.equal((await resetFields(email)).resetCodeHash, before);
  });

  test('rejects a missing or malformed email', async () => {
    for (const email of [undefined, '', 'not-an-email', { $gt: '' }]) {
      const r = await api('POST', '/auth/forgot-password', { body: { email } });
      assert.equal(r.status, 400, JSON.stringify(email));
    }
  });
});

describe('POST /auth/reset-password', () => {
  test('a valid code sets the new password, signs out every session and works once', async () => {
    const { email, password, token } = await newAccount();
    const code = await requestCode(email);

    const r = await api('POST', '/auth/reset-password', { body: { email, code, password: 'brandNewPass9' } });
    assert.equal(r.status, 200);
    assert.equal(r.body.success, true);

    assert.equal((await api('GET', '/auth/me', { token })).status, 401, 'old session revoked');
    assert.equal((await api('POST', '/auth/login', { body: { email, password } })).status, 401);
    assert.equal((await api('POST', '/auth/login', { body: { email, password: 'brandNewPass9' } })).status, 200);

    const reuse = await api('POST', '/auth/reset-password', { body: { email, code, password: 'anotherPass9' } });
    assert.equal(reuse.status, 400, 'single use');
    const doc = await resetFields(email);
    assert.equal(doc.resetCodeHash, undefined);
  });

  test('accepts the code without the dash and in lower case', async () => {
    const { email } = await newAccount();
    const code = (await requestCode(email)).replace('-', '').toLowerCase();
    const r = await api('POST', '/auth/reset-password', { body: { email, code, password: 'brandNewPass9' } });
    assert.equal(r.status, 200);
  });

  test('wrong code, unknown email and no code requested all get the same answer', async () => {
    const { email } = await newAccount();
    const fresh = await newAccount();
    await requestCode(email);
    const wrong = await api('POST', '/auth/reset-password', { body: { email, code: 'AAAA-AAAA', password: 'brandNewPass9' } });
    const unknown = await api('POST', '/auth/reset-password', {
      body: { email: 'ghost@example.com', code: 'AAAA-AAAA', password: 'brandNewPass9' },
    });
    const none = await api('POST', '/auth/reset-password', {
      body: { email: fresh.email, code: 'AAAA-AAAA', password: 'brandNewPass9' },
    });
    assert.equal(wrong.status, 400);
    assert.deepEqual(wrong, unknown);
    assert.deepEqual(wrong, none);
  });

  test('locks the code after 5 wrong guesses, even if sent in parallel', async () => {
    const { email, password } = await newAccount();
    const code = await requestCode(email);
    const guesses = Array.from({ length: 8 }, () =>
      api('POST', '/auth/reset-password', { body: { email, code: 'ZZZZ-ZZZZ', password: 'brandNewPass9' } }),
    );
    for (const r of await Promise.all(guesses)) assert.equal(r.status, 400);

    const right = await api('POST', '/auth/reset-password', { body: { email, code, password: 'brandNewPass9' } });
    assert.equal(right.status, 400, 'the real code no longer works');
    assert.equal((await api('POST', '/auth/login', { body: { email, password } })).status, 200, 'password unchanged');
  });

  test('an expired code is rejected', async () => {
    const { email } = await newAccount();
    const code = await requestCode(email);
    await User.updateOne({ email }, { resetCodeExpires: new Date(Date.now() - 1000) });
    const r = await api('POST', '/auth/reset-password', { body: { email, code, password: 'brandNewPass9' } });
    assert.equal(r.status, 400);
  });

  test('a new code replaces the previous one', async () => {
    const { email } = await newAccount();
    const first = await requestCode(email);
    await ageCode(email);
    const second = await requestCode(email);
    assert.notEqual(first, second);
    const old = await api('POST', '/auth/reset-password', { body: { email, code: first, password: 'brandNewPass9' } });
    assert.equal(old.status, 400);
    const latest = await api('POST', '/auth/reset-password', { body: { email, code: second, password: 'brandNewPass9' } });
    assert.equal(latest.status, 200);
  });

  test('a too-short password is refused before spending a guess', async () => {
    const { email } = await newAccount();
    const code = await requestCode(email);
    const short = await api('POST', '/auth/reset-password', { body: { email, code, password: 'short' } });
    assert.equal(short.status, 400);
    assert.ok(short.body.errors.password);
    assert.equal((await resetFields(email)).resetCodeAttempts, 0);
    const ok = await api('POST', '/auth/reset-password', { body: { email, code, password: 'longEnough99' } });
    assert.equal(ok.status, 200);
  });

  test('changing the password from the profile cancels an outstanding code', async () => {
    const { email, password, token } = await newAccount();
    const code = await requestCode(email);
    const changed = await api('PUT', '/users/password', {
      token,
      body: { currentPassword: password, newPassword: 'profilePass99' },
    });
    assert.equal(changed.status, 200);
    const r = await api('POST', '/auth/reset-password', { body: { email, code, password: 'brandNewPass9' } });
    assert.equal(r.status, 400);
  });

  test("resetting one account leaves other accounts alone", async () => {
    const a = await newAccount();
    const b = await newAccount('otherPass123');
    const code = await requestCode(a.email);
    await api('POST', '/auth/reset-password', { body: { email: a.email, code, password: 'brandNewPass9' } });
    assert.equal((await api('GET', '/auth/me', { token: b.token })).status, 200);
    assert.equal((await api('POST', '/auth/login', { body: { email: b.email, password: b.password } })).status, 200);
  });

  test('rejects non-string fields', async () => {
    const r = await api('POST', '/auth/reset-password', {
      body: { email: { $ne: null }, code: { $ne: null }, password: 'brandNewPass9' },
    });
    assert.equal(r.status, 400);
  });
});
