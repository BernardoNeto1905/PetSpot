import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { test } from "node:test";

const host = process.env.FIRESTORE_EMULATOR_HOST ?? "127.0.0.1:8080";
const project = process.env.GCLOUD_PROJECT ?? "demo-petspot";
assert.match(host, /^(127\.0\.0\.1|localhost):[0-9]+$/);
assert.match(project, /^demo-/);
const database = `projects/${project}/databases/(default)`;
const endpoint = `http://${host}/v1/${database}/documents`;
const suffix = randomUUID();
const alice = `alice-${suffix}`;
const bob = `bob-${suffix}`;

function headers(uid, verified = false) {
  if (!uid) return { "Content-Type": "application/json" };
  const now = Math.floor(Date.now() / 1000);
  const encode = (data) => Buffer.from(JSON.stringify(data)).toString("base64url");
  const token = `${encode({ alg: "none", typ: "JWT" })}.${encode({
    iss: `https://securetoken.google.com/${project}`,
    aud: project,
    sub: uid,
    user_id: uid,
    iat: now,
    exp: now + 3600,
    email: `${uid}@example.test`,
    email_verified: verified,
    firebase: { sign_in_provider: "password" },
  })}.`;
  return { "Content-Type": "application/json", Authorization: `Bearer ${token}` };
}

function value(input) {
  if (input === null) return { nullValue: null };
  if (Buffer.isBuffer(input)) return { bytesValue: input.toString("base64") };
  if (input instanceof Date) return { timestampValue: input.toISOString() };
  if (Array.isArray(input)) return { arrayValue: { values: input.map(value) } };
  if (typeof input === "number") return { integerValue: String(input) };
  if (typeof input === "boolean") return { booleanValue: input };
  return { stringValue: input };
}

function write(path, fields, { patch = false, serverTimestamp } = {}) {
  const operation = {
    update: {
      name: `${database}/documents/${path}`,
      fields: Object.fromEntries(Object.entries(fields).map(([key, data]) => [key, value(data)])),
    },
  };
  if (patch) operation.updateMask = { fieldPaths: Object.keys(fields) };
  if (serverTimestamp) {
    operation.updateTransforms = [{ fieldPath: serverTimestamp, setToServerValue: "REQUEST_TIME" }];
  }
  return operation;
}

function remove(path) {
  return { delete: `${database}/documents/${path}` };
}

async function request(path, { uid, verified, method = "GET", data, expected = 200 } = {}) {
  const response = await fetch(endpoint + path, {
    method,
    headers: headers(uid, verified),
    body: data === undefined ? undefined : JSON.stringify(data),
  });
  const result = await response.text();
  assert.equal(response.status, expected, `${method} ${path}: ${result}`);
  return result ? JSON.parse(result) : null;
}

function commit(uid, writes, expected = 200) {
  return request(":commit", { uid, method: "POST", data: { writes }, expected });
}

test("duas contas acedem apenas ao próprio perfil, animais, PDFs e lembretes", async () => {
  for (const [owner, other] of [[alice, bob], [bob, alice]]) {
    const user = `users/${owner}`;
    const pet = `${user}/pets/pet`;
    const document = `${pet}/documents/pdf`;
    const reminder = `${user}/reminders/event`;
    await commit(owner, [write(user, { name: owner }), write(pet, { userId: owner })]);
    const pdf = { name: "registo.pdf", pdfData: Buffer.from("%PDF-1.7") };
    const newPDF = { serverTimestamp: "createdAt" };
    await commit(owner, [write(document, pdf, newPDF), write(reminder, { title: "Vacina" })]);
    await commit(owner, [write(`${pet}/documents/oversize`, { ...pdf, pdfData: Buffer.alloc(700 * 1024 + 1) }, newPDF)], 403);
    for (const path of [user, pet, document, reminder]) {
      await request(`/${path}`, { uid: owner });
      await request(`/${path}`, { uid: other, expected: 403 });
      await request(`/${path}`, { expected: 403 });
      await commit(other, [write(path, { name: "Não permitido" }, { patch: true })], 403);
      await commit(other, [remove(path)], 403);
    }
    for (const path of [`${user}/pets`, `${pet}/documents`, `${user}/reminders`]) {
      await request(`/${path}`, { uid: owner });
      await request(`/${path}`, { uid: other, expected: 403 });
    }
    await commit(owner, [write(pet, { isDeleting: true }, { patch: true })]);
    await commit(owner, [write(`${pet}/documents/late`, pdf, newPDF)], 403);
    await commit(owner, [remove(document), remove(pet)]);
    await request(`/${document}`, { uid: owner, expected: 404 });
  }
});

test("contas sem email confirmado publicam, interagem e limpam os dados associados", async () => {
  const id = `post-${suffix}`;
  const imageID = `image-${suffix}`;
  const post = `communityItems/${id}`;
  const image = `communityImages/${imageID}`;
  const comment = `${post}/comments/comment`;
  const like = `${post}/likes/${bob}`;
  const report = `communityReports/${id}/reporters/${bob}`;
  const blocked = `users/${bob}/blockedUsers/${alice}`;
  await commit(alice, [
    write(post, { id, authorId: alice, type: "post", content: "Inicial", likesCount: 0, commentsCount: 0,
      participantsCount: 0, imageURLs: [imageID], createdAt: new Date() }),
    write(image, { itemID: id, userID: alice, contentType: "image/jpeg", imageData: Buffer.from([255, 216, 255, 217]) }),
  ]);
  await request(`/${post}`, { uid: bob, verified: false });
  await request(`/${post}`, { uid: bob, verified: true });
  await request(`/${post}`, { expected: 403 });
  await commit(bob, [
    write(like, { userId: bob, createdAt: new Date() }),
    write(post, { likesCount: 1 }, { patch: true }),
  ]);
  await commit(bob, [
    write(comment, { authorId: bob, authorName: "Bob", content: "Comentário", createdAt: new Date() }),
    write(post, { commentsCount: 1, lastCommentMutation: "comment" }, { patch: true }),
  ]);
  await commit(bob, [write(post, { likesCount: 5 }, { patch: true })], 403);
  await commit(alice, [write(post, { commentsCount: 0 }, { patch: true })], 403);
  await commit(alice, [write(post, { content: "Editado" }, { patch: true })]);
  const edited = await request(`/${post}`, { uid: alice });
  assert.equal(edited.fields.likesCount.integerValue, "1");
  assert.equal(edited.fields.commentsCount.integerValue, "1");

  await commit(bob, [write(report, { postID: id, authorID: alice, reporterID: bob, reason: "Spam" }, { serverTimestamp: "createdAt" })]);
  await request(`/${report}`, { uid: bob });
  await request(`/${report}`, { uid: alice, expected: 403 });
  await commit(bob, [write(blocked, { name: "Alice" }, { serverTimestamp: "createdAt" })]);
  await request(`/${blocked}`, { uid: bob });
  await request(`/${blocked}`, { uid: alice, expected: 403 });
  await commit(bob, [remove(blocked)]);
  await request(`/${blocked}`, { uid: bob, expected: 404 });

  await commit(alice, [write(post, { isDeleting: true }, { patch: true })]);
  await request(`/${post}/likes`, { uid: alice });
  await commit(bob, [
    write(`${post}/comments/late`, { authorId: bob, authorName: "Bob", content: "Novo", createdAt: new Date() }),
    write(post, { commentsCount: 2, lastCommentMutation: "late" }, { patch: true }),
  ], 403);
  await commit(alice, [remove(comment), remove(like), remove(image)]);
  await commit(alice, [remove(post)]);
  await request(`/${comment}`, { uid: bob, expected: 403 });
  for (const path of [image, like, post]) {
    await request(`/${path}`, { uid: bob, expected: 404 });
  }
});

test("o encontro e a inscrição do anfitrião são gravados juntos", async () => {
  const id = `meetup-${suffix}`;
  const post = `communityItems/${id}`;
  const host = `${post}/participants/${alice}`;
  const guest = `${post}/participants/${bob}`;
  await commit(alice, [
    write(post, { id, authorId: alice, type: "meetup", likesCount: 0, commentsCount: 0,
      participantsCount: 1, maxParticipants: 2, meetupStatus: "open", createdAt: new Date() }),
    write(host, { authorId: alice, status: "confirmed" }),
  ]);
  const message = `${post}/messages/one`;
  const send = (authorId) => write(message, { authorId, authorName: "Participante", text: "Até amanhã!" }, { serverTimestamp: "createdAt" });
  await commit(bob, [send(bob)], 403);
  await commit(bob, [
    write(guest, { authorId: bob, status: "confirmed" }),
    write(post, { participantsCount: 2, meetupStatus: "full" }, { patch: true }),
  ]);
  await commit(bob, [send(alice)], 403);
  await commit(bob, [send(bob)]);
  await request("/" + message, { uid: alice });
  await request("/" + message, { expected: 403 });
  await commit(bob, [
    remove(guest),
    write(post, { participantsCount: 1, meetupStatus: "open" }, { patch: true }),
  ]);
  await commit(alice, [write(post, { isDeleting: true }, { patch: true })]);
  await request("/" + message, { uid: bob, expected: 403 });
  await commit(alice, [remove(message), remove(host)]);
  await commit(alice, [remove(post)]);
});

test("dois resultados com a mesma data mantêm uma ordem estável entre páginas", async () => {
  const ids = ["a", "b", "c"].map((letter) => `page-${suffix}-${letter}`);
  const createdAt = new Date();
  await commit(alice, ids.map((id) => write(`communityItems/${id}`, {
    id, authorId: alice, type: "post", likesCount: 0, commentsCount: 0, participantsCount: 0,
    createdAt,
  })));
  const query = {
    from: [{ collectionId: "communityItems" }],
    orderBy: ["createdAt", "__name__"].map((fieldPath) => ({ field: { fieldPath }, direction: "DESCENDING" })),
    limit: 2,
  };
  const page = await request(":runQuery", { uid: bob, method: "POST", data: { structuredQuery: query } });
  const result = page.filter(({ document }) => document).map(({ document }) => document);
  assert.deepEqual(result.map((document) => document.name.split("/").at(-1)), [ids[2], ids[1]]);
  const last = result.at(-1);
  const next = await request(":runQuery", {
    uid: bob,
    method: "POST",
    data: {
      structuredQuery: {
        ...query,
        startAt: { values: [last.fields.createdAt, { referenceValue: last.name }], before: false },
      },
    },
  });
  assert.deepEqual(next.filter(({ document }) => document).map(({ document }) => document.name.split("/").at(-1)), [ids[0]]);
  await commit(alice, ids.map((id) => write(`communityItems/${id}`, { isDeleting: true }, { patch: true })));
  await commit(alice, ids.map((id) => remove(`communityItems/${id}`)));
});
