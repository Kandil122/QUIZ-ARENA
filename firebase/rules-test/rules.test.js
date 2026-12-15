// Firestore security rules tests for Quiz Arena (D-17 #65). Owner: Member D.
//
// Each write below mirrors what the app's repositories do (same documents,
// same fields, same transactions), so a passing test means the real app is
// allowed and a cheating client is not.
//
// Run with the Firestore emulator: `npm run emulator` (see README.md).

import { after, afterEach, before, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  increment,
  limit,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-quiz-arena',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

afterEach(async () => {
  await env.clearFirestore();
});

after(async () => {
  await env.cleanup();
});

// ---------- Who is calling ----------

/** A registered player (email and password). */
const player = (uid) =>
  env.authenticatedContext(uid, { firebase: { sign_in_provider: 'password' } })
    .firestore();

/** "Continue as guest": anonymous auth. */
const guest = (uid = 'guest') =>
  env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } })
    .firestore();

const signedOut = () => env.unauthenticatedContext().firestore();

/** Writes data with the rules switched off, to set up a test. */
const seed = (path, data) =>
  env.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), path), data),
  );

// ---------- The app's writes ----------

/** ProfileRepositoryImpl.createProfile (D-08). */
function register(db, uid, nickname) {
  const lower = nickname.toLowerCase();
  return runTransaction(db, async (tx) => {
    const reserved = await tx.get(doc(db, 'nicknames', lower));
    if (reserved.exists()) throw new Error('taken');
    tx.set(doc(db, 'nicknames', lower), {
      uid,
      nickname,
      createdAt: serverTimestamp(),
    });
    tx.set(doc(db, 'profiles', uid), {
      uid,
      nickname,
      nicknameLower: lower,
      createdAt: serverTimestamp(),
      totalPoints: 0,
      gamesPlayed: 0,
      totalCorrect: 0,
      totalAnswered: 0,
      dailyStreak: 0,
      bestDailyStreak: 0,
    });
  });
}

/** Sets up a registered player with a profile. */
async function registered(uid, nickname) {
  await seed(`nicknames/${nickname.toLowerCase()}`, { uid, nickname });
  await seed(`profiles/${uid}`, {
    uid,
    nickname,
    nicknameLower: nickname.toLowerCase(),
    totalPoints: 0,
    gamesPlayed: 0,
    totalCorrect: 0,
    totalAnswered: 0,
    dailyStreak: 0,
    bestDailyStreak: 0,
  });
}

const score = (uid, overrides = {}) => ({
  scoreId: 'score-1',
  uid,
  nickname: uid,
  matchId: 'match-1',
  mode: 'solo',
  points: 120,
  correct: 6,
  total: 10,
  categoryId: 9,
  difficulty: 'easy',
  weekId: '2026-W51',
  playedAt: Timestamp.fromDate(new Date('2026-12-15T10:00:00Z')),
  createdAt: serverTimestamp(),
  ...overrides,
});

/** LeaderboardRepositoryImpl.submitScore (D-10 + D-11). */
function submitScore(db, s) {
  return runTransaction(db, async (tx) => {
    const scoreRef = doc(db, 'scores', s.scoreId);
    const profileRef = doc(db, 'profiles', s.uid);
    const weekRef = doc(db, 'weekly', s.weekId, 'entries', s.uid);
    if ((await tx.get(scoreRef)).exists()) return;
    await tx.get(profileRef);
    const week = await tx.get(weekRef);
    const best = week.data()?.bestPoints;
    tx.set(scoreRef, s);
    tx.update(profileRef, {
      totalPoints: increment(s.points),
      gamesPlayed: increment(1),
      totalCorrect: increment(s.correct),
      totalAnswered: increment(s.total),
      lastScoreAt: serverTimestamp(),
    });
    if (best === undefined || s.points > best) {
      tx.set(weekRef, {
        uid: s.uid,
        nickname: s.nickname,
        bestPoints: s.points,
        bestScoreId: s.scoreId,
        updatedAt: serverTimestamp(),
      });
    }
  });
}

const question = (i) => ({
  id: `q${i}`,
  text: `Question ${i}?`,
  options: ['A', 'B', 'C', 'D'],
  correctIndex: i % 4,
  categoryId: 22,
  categoryName: 'Geography',
  difficulty: 'easy',
});

const questions = (n) => Array.from({ length: n }, (_, i) => question(i));

const result = (uid, overrides = {}) => ({
  uid,
  nickname: uid,
  points: 90,
  correct: 4,
  total: 5,
  timeTakenMs: 30000,
  completedAt: Timestamp.fromDate(new Date('2026-12-15T10:00:00Z')),
  ...overrides,
});

const challenge = (overrides = {}) => ({
  challengeId: 'c1',
  fromUid: 'host',
  fromNickname: 'Host',
  toUid: 'friend',
  toNickname: 'Friend',
  questions: questions(5),
  categoryName: 'Geography',
  difficulty: 'easy',
  fromResult: result('host'),
  toResult: null,
  status: 'pending',
  createdAt: Timestamp.fromDate(new Date('2026-12-15T10:00:00Z')),
  completedAt: null,
  ...overrides,
});

/** ChallengeRepositoryImpl.submitAttempt (D-12). */
function submitAttempt(db, uid, attemptId, res = result(uid)) {
  return runTransaction(db, async (tx) => {
    const challengeRef = doc(db, 'challenges', 'c1');
    const attemptRef = doc(db, 'challenges', 'c1', 'attempts', uid);
    if (!(await tx.get(challengeRef)).exists()) throw new Error('missing');
    const recorded = await tx.get(attemptRef);
    if (recorded.exists()) {
      if (recorded.data().attemptId === attemptId) return;
      throw new Error('conflict');
    }
    tx.set(attemptRef, {
      attemptId,
      uid,
      result: res,
      createdAt: serverTimestamp(),
    });
    tx.update(challengeRef, {
      toResult: res,
      status: 'completed',
      completedAt: serverTimestamp(),
    });
  });
}

/** SharedPackRemoteImpl.uploadPack (D-14). */
function uploadPack(db, uid, code = 'K7P2QX', overrides = {}) {
  return runTransaction(db, async (tx) => {
    const ref = doc(db, 'shared_packs', code);
    if ((await tx.get(ref)).exists()) throw new Error('taken');
    tx.set(ref, {
      shareCode: code,
      title: 'Family trivia',
      description: '',
      authorUid: uid,
      authorNickname: uid,
      questions: questions(3),
      questionCount: 3,
      createdAt: serverTimestamp(),
      ...overrides,
    });
  });
}

// ---------- profiles and nicknames ----------

describe('profiles and nicknames', () => {
  test('a registered player creates their profile and nickname', async () => {
    await assertSucceeds(register(player('sara'), 'sara', 'Sara_Q'));
  });

  test('a guest cannot create a profile', async () => {
    await assertFails(register(guest('g1'), 'g1', 'GuestName'));
  });

  test('a nickname is unique, ignoring case', async () => {
    await register(player('sara'), 'sara', 'Sara_Q');
    // The app's own check stops it; a client that skips the check is
    // stopped by the rules, because the document already exists.
    await assertFails(
      setDoc(doc(player('omar'), 'nicknames', 'sara_q'), {
        uid: 'omar',
        nickname: 'SARA_Q',
        createdAt: serverTimestamp(),
      }),
    );
  });

  test('a nickname cannot be reserved without the profile', async () => {
    await assertFails(
      setDoc(doc(player('omar'), 'nicknames', 'omar'), {
        uid: 'omar',
        nickname: 'Omar',
        createdAt: serverTimestamp(),
      }),
    );
  });

  test('a nickname cannot be reserved for someone else', async () => {
    const db = player('omar');
    await assertFails(
      runTransaction(db, async (tx) => {
        tx.set(doc(db, 'nicknames', 'omar'), {
          uid: 'sara',
          nickname: 'Omar',
          createdAt: serverTimestamp(),
        });
        tx.set(doc(db, 'profiles', 'sara'), {
          uid: 'sara',
          nickname: 'Omar',
          nicknameLower: 'omar',
          totalPoints: 0,
          gamesPlayed: 0,
          totalCorrect: 0,
          totalAnswered: 0,
          dailyStreak: 0,
          bestDailyStreak: 0,
        });
      }),
    );
  });

  test('a new profile cannot start with points', async () => {
    const db = player('omar');
    await assertFails(
      runTransaction(db, async (tx) => {
        tx.set(doc(db, 'nicknames', 'omar'), {
          uid: 'omar',
          nickname: 'Omar',
          createdAt: serverTimestamp(),
        });
        tx.set(doc(db, 'profiles', 'omar'), {
          uid: 'omar',
          nickname: 'Omar',
          nicknameLower: 'omar',
          totalPoints: 99999,
          gamesPlayed: 0,
          totalCorrect: 0,
          totalAnswered: 0,
          dailyStreak: 0,
          bestDailyStreak: 0,
        });
      }),
    );
  });

  test('nicknames are never changed or deleted', async () => {
    await registered('sara', 'Sara');
    const db = player('sara');
    await assertFails(updateDoc(doc(db, 'nicknames', 'sara'), { uid: 'x' }));
    await assertFails(deleteDoc(doc(db, 'nicknames', 'sara')));
  });

  test('signed-in players and guests can read profiles; nobody else', async () => {
    await registered('sara', 'Sara');
    await assertSucceeds(getDoc(doc(player('omar'), 'profiles', 'sara')));
    await assertSucceeds(getDoc(doc(guest(), 'profiles', 'sara')));
    await assertFails(getDoc(doc(signedOut(), 'profiles', 'sara')));
  });

  test('only the owner updates a profile, and never its nickname', async () => {
    await registered('sara', 'Sara');
    await assertFails(
      updateDoc(doc(player('omar'), 'profiles', 'sara'), {
        dailyStreak: 1,
        bestDailyStreak: 1,
        lastPlayedDate: '2026-12-15',
      }),
    );
    await assertFails(
      updateDoc(doc(player('sara'), 'profiles', 'sara'), { nickname: 'Queen' }),
    );
    await assertFails(deleteDoc(doc(player('sara'), 'profiles', 'sara')));
  });

  test('the owner records the daily streak (D-18)', async () => {
    await registered('sara', 'Sara');
    await assertSucceeds(
      updateDoc(doc(player('sara'), 'profiles', 'sara'), {
        dailyStreak: 1,
        bestDailyStreak: 1,
        lastPlayedDate: '2026-12-15',
      }),
    );
  });
});

// ---------- scores and weekly ----------

describe('scores and the weekly board', () => {
  test('a registered player uploads a score once', async () => {
    await registered('sara', 'Sara');
    const db = player('sara');
    await assertSucceeds(submitScore(db, score('sara')));
    // A retry after a lost connection reads the score and stops.
    await assertSucceeds(submitScore(db, score('sara')));

    const profile = await getDoc(doc(db, 'profiles', 'sara'));
    if (profile.data().gamesPlayed !== 1) throw new Error('counted twice');
  });

  test('a guest cannot upload a score', async () => {
    // Even with a profile under the guest's uid, the upload is refused.
    await registered('g1', 'GuestOne');
    await assertFails(submitScore(guest('g1'), score('g1')));
  });

  test('a score for another player is refused', async () => {
    await registered('sara', 'Sara');
    await registered('omar', 'Omar');
    await assertFails(submitScore(player('omar'), score('sara')));
  });

  test('impossible numbers are refused', async () => {
    await registered('sara', 'Sara');
    const db = player('sara');
    // More than 55 points per question.
    await assertFails(submitScore(db, score('sara', { points: 5000 })));
    // More correct answers than questions.
    await assertFails(submitScore(db, score('sara', { correct: 11 })));
    // Pass-and-play and pack games are not uploaded.
    await assertFails(submitScore(db, score('sara', { mode: 'pack' })));
  });

  test('a profile cannot be inflated without a score', async () => {
    await registered('sara', 'Sara');
    await assertFails(
      updateDoc(doc(player('sara'), 'profiles', 'sara'), {
        totalPoints: increment(100000),
        gamesPlayed: increment(1),
        totalCorrect: increment(10),
        totalAnswered: increment(10),
        lastScoreAt: serverTimestamp(),
      }),
    );
  });

  test('a score is read only by its owner, and never changed', async () => {
    await registered('sara', 'Sara');
    await submitScore(player('sara'), score('sara'));
    await assertSucceeds(getDoc(doc(player('sara'), 'scores', 'score-1')));
    await assertFails(getDoc(doc(player('omar'), 'scores', 'score-1')));
    await assertFails(
      updateDoc(doc(player('sara'), 'scores', 'score-1'), { points: 1 }),
    );
    await assertFails(deleteDoc(doc(player('sara'), 'scores', 'score-1')));
  });

  test('a higher score replaces the weekly best; a lower one cannot', async () => {
    await registered('sara', 'Sara');
    const db = player('sara');
    await assertSucceeds(submitScore(db, score('sara', { points: 100 })));
    await assertSucceeds(
      submitScore(db, score('sara', { scoreId: 'score-2', points: 150 })),
    );
    await assertSucceeds(
      submitScore(db, score('sara', { scoreId: 'score-3', points: 50 })),
    );
    const week = await getDoc(doc(db, 'weekly', '2026-W51', 'entries', 'sara'));
    if (week.data().bestPoints !== 150) throw new Error('best was lowered');

    // Writing a lower best directly is refused.
    await assertFails(
      setDoc(doc(db, 'weekly', '2026-W51', 'entries', 'sara'), {
        uid: 'sara',
        nickname: 'Sara',
        bestPoints: 50,
        bestScoreId: 'score-3',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('a weekly entry needs a matching score', async () => {
    await registered('sara', 'Sara');
    await assertFails(
      setDoc(doc(player('sara'), 'weekly', '2026-W51', 'entries', 'sara'), {
        uid: 'sara',
        nickname: 'Sara',
        bestPoints: 9999,
        bestScoreId: 'no-such-score',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('everyone signed in can read the weekly board', async () => {
    await registered('sara', 'Sara');
    await submitScore(player('sara'), score('sara'));
    await assertSucceeds(
      getDocs(
        query(
          collection(guest(), 'weekly', '2026-W51', 'entries'),
          orderBy('bestPoints', 'desc'),
          limit(50),
        ),
      ),
    );
  });
});

// ---------- challenges and attempts ----------

describe('challenges and attempts', () => {
  test('a registered player challenges a friend', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await assertSucceeds(
      setDoc(doc(player('host'), 'challenges', 'c1'), challenge()),
    );
  });

  test('a guest cannot send a challenge', async () => {
    await registered('friend', 'Friend');
    await assertFails(
      setDoc(
        doc(guest('host'), 'challenges', 'c1'),
        challenge(),
      ),
    );
  });

  test('a challenge is sent only as yourself, to someone else who exists', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await assertFails(
      setDoc(doc(player('friend'), 'challenges', 'c1'), challenge()),
    );
    await assertFails(
      setDoc(
        doc(player('host'), 'challenges', 'c1'),
        challenge({ toUid: 'host', toNickname: 'Host' }),
      ),
    );
    await assertFails(
      setDoc(
        doc(player('host'), 'challenges', 'c1'),
        challenge({ toUid: 'ghost' }),
      ),
    );
  });

  test('a challenge cannot start completed or with too few questions', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    const db = player('host');
    await assertFails(
      setDoc(
        doc(db, 'challenges', 'c1'),
        challenge({ status: 'completed', toResult: result('friend') }),
      ),
    );
    await assertFails(
      setDoc(
        doc(db, 'challenges', 'c1'),
        challenge({
          questions: questions(4),
          fromResult: result('host', { total: 4 }),
        }),
      ),
    );
  });

  test('only the two players can read a challenge', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await seed('challenges/c1', challenge());
    await assertSucceeds(getDoc(doc(player('host'), 'challenges', 'c1')));
    await assertSucceeds(getDoc(doc(player('friend'), 'challenges', 'c1')));
    await assertFails(getDoc(doc(player('omar'), 'challenges', 'c1')));
  });

  test('the incoming and sent lists are allowed for your own uid only', async () => {
    await seed('challenges/c1', challenge());
    const list = (db, field, uid) =>
      getDocs(
        query(
          collection(db, 'challenges'),
          where(field, '==', uid),
          orderBy('createdAt', 'desc'),
          limit(30),
        ),
      );
    await assertSucceeds(list(player('friend'), 'toUid', 'friend'));
    await assertSucceeds(list(player('host'), 'fromUid', 'host'));
    await assertFails(list(player('omar'), 'toUid', 'friend'));
  });

  test('the friend plays once; a retry is fine, a second attempt is not', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await seed('challenges/c1', challenge());
    const db = player('friend');

    await assertSucceeds(submitAttempt(db, 'friend', 'attempt-1'));
    await assertSucceeds(submitAttempt(db, 'friend', 'attempt-1'));
    // The app throws Conflict here; a client that writes anyway is
    // refused because an attempt can never be overwritten.
    await assertFails(
      setDoc(doc(db, 'challenges', 'c1', 'attempts', 'friend'), {
        attemptId: 'attempt-2',
        uid: 'friend',
        result: result('friend', { points: 200 }),
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(db, 'challenges', 'c1'), {
        toResult: result('friend', { points: 200 }),
      }),
    );
    await assertFails(
      deleteDoc(doc(db, 'challenges', 'c1', 'attempts', 'friend')),
    );
  });

  test('the challenger cannot record the friend\'s result', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await seed('challenges/c1', challenge());
    await assertFails(submitAttempt(player('host'), 'host', 'attempt-1'));
  });

  test('a challenge cannot be completed without an attempt', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await seed('challenges/c1', challenge());
    await assertFails(
      updateDoc(doc(player('friend'), 'challenges', 'c1'), {
        toResult: result('friend'),
        status: 'completed',
        completedAt: serverTimestamp(),
      }),
    );
  });

  test('the friend cannot change the questions or the challenger result', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await seed('challenges/c1', challenge());
    await assertFails(
      updateDoc(doc(player('friend'), 'challenges', 'c1'), {
        fromResult: result('host', { points: 0 }),
      }),
    );
    await assertFails(
      updateDoc(doc(player('friend'), 'challenges', 'c1'), {
        questions: questions(6),
      }),
    );
  });

  test('both players can read the attempt; others cannot', async () => {
    await registered('host', 'Host');
    await registered('friend', 'Friend');
    await seed('challenges/c1', challenge());
    await submitAttempt(player('friend'), 'friend', 'attempt-1');
    const path = ['challenges', 'c1', 'attempts', 'friend'];
    await assertSucceeds(getDoc(doc(player('host'), ...path)));
    await assertSucceeds(getDoc(doc(player('friend'), ...path)));
    await assertFails(getDoc(doc(player('omar'), ...path)));
  });

  test('challenges are never deleted', async () => {
    await seed('challenges/c1', challenge());
    await assertFails(deleteDoc(doc(player('host'), 'challenges', 'c1')));
  });
});

// ---------- shared packs ----------

describe('shared packs', () => {
  test('a registered player shares a pack; a guest imports it', async () => {
    await assertSucceeds(uploadPack(player('sara'), 'sara'));
    await assertSucceeds(getDoc(doc(guest(), 'shared_packs', 'K7P2QX')));
  });

  test('a guest cannot share a pack', async () => {
    await assertFails(uploadPack(guest('g1'), 'g1'));
  });

  test('a shared pack never changes', async () => {
    await uploadPack(player('sara'), 'sara');
    await assertFails(
      setDoc(doc(player('sara'), 'shared_packs', 'K7P2QX'), {
        shareCode: 'K7P2QX',
        title: 'Changed',
        description: '',
        authorUid: 'sara',
        authorNickname: 'sara',
        questions: questions(3),
        questionCount: 3,
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(player('sara'), 'shared_packs', 'K7P2QX')));
  });

  test('a pack needs a valid code and its own author', async () => {
    await assertFails(uploadPack(player('sara'), 'sara', 'BAD0O1'));
    await assertFails(
      uploadPack(player('sara'), 'sara', 'K7P2QX', { authorUid: 'omar' }),
    );
    await assertFails(
      uploadPack(player('sara'), 'sara', 'K7P2QX', { questionCount: 99 }),
    );
  });
});

// ---------- daily ----------

describe('daily challenge', () => {
  const daily = (uid, overrides = {}) => ({
    date: '2026-12-15',
    questions: questions(10),
    createdBy: uid,
    createdAt: serverTimestamp(),
    ...overrides,
  });

  test('the first player of the day creates it, guests too', async () => {
    await assertSucceeds(
      setDoc(doc(guest('g1'), 'daily', '2026-12-15'), daily('g1')),
    );
  });

  test('it is created once and never updated', async () => {
    await setDoc(doc(player('sara'), 'daily', '2026-12-15'), daily('sara'));
    await assertFails(
      setDoc(
        doc(player('omar'), 'daily', '2026-12-15'),
        daily('omar'),
      ),
    );
    await assertFails(
      updateDoc(doc(player('sara'), 'daily', '2026-12-15'), {
        questions: questions(5),
      }),
    );
    await assertFails(deleteDoc(doc(player('sara'), 'daily', '2026-12-15')));
  });

  test('the document id must be the date it holds', async () => {
    await assertFails(
      setDoc(doc(player('sara'), 'daily', 'tomorrow'), daily('sara', {
        date: 'tomorrow',
      })),
    );
    await assertFails(
      setDoc(doc(player('sara'), 'daily', '2026-12-15'), daily('sara', {
        date: '2026-12-16',
      })),
    );
  });

  test('a signed-out device cannot read or create it', async () => {
    await assertFails(getDoc(doc(signedOut(), 'daily', '2026-12-15')));
    await assertFails(
      setDoc(doc(signedOut(), 'daily', '2026-12-15'), daily('x')),
    );
  });
});
