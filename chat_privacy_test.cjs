
const fs = require('node:fs');
const path = require('node:path');

const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

async function main() {
  const customerUid = process.env.CUSTOMER_UID;
  const vendorUid = process.env.VENDOR_UID;

  if (!customerUid || !vendorUid || customerUid === vendorUid) {
    throw new Error('CUSTOMER_UID and VENDOR_UID are required.');
  }

  // Simulated authenticated outsider.
  const outsiderUid = 'security-test-outsider';

  const env = await initializeTestEnvironment({
    projectId: 'demo-meeaad',
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: fs.readFileSync(
        path.join(__dirname, 'firestore.rules'),
        'utf8'
      ),
    },
  });

  const customerDb = env.authenticatedContext(customerUid).firestore();
  const outsiderDb = env.authenticatedContext(outsiderUid).firestore();

  const runId = Date.now().toString();
  const chatId = `privacy-test-chat-${runId}`;
  const messageId = `privacy-test-message-${runId}`;
  const forgedId = `privacy-test-forged-${runId}`;

  const chatRef = (db) => db.collection('chats').doc(chatId);
  const messageRef = (db, id = messageId) =>
    db.collection('messages').doc(id);

  try {
    // Create temporary test data.
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();

      await chatRef(db).set({
        customerId: customerUid,
        vendorId: vendorUid,
        participantIds: [customerUid, vendorUid],
        lastMessage: 'Private message',
        lastMessageAt: new Date(),
        createdAt: new Date(),
      });

      await messageRef(db).set({
        chatId,
        senderId: customerUid,
        receiverId: vendorUid,
        content: 'Private message',
        messageType: 'text',
        isRead: false,
        createdAt: new Date(),
      });
    });

    // Control test: legitimate participant can read.
    await assertSucceeds(chatRef(customerDb).get());
    console.log('PASS 1: Customer can read own chat');

    // Outsider must not read the chat.
    await assertFails(chatRef(outsiderDb).get());
    console.log('PASS 2: Outsider cannot read chat');

    // Outsider must not read a message directly.
    await assertFails(messageRef(outsiderDb).get());
    console.log('PASS 3: Outsider cannot read message');

    // Outsider must not list messages from this chat.
    await assertFails(
      outsiderDb.collection('messages')
        .where('chatId', '==', chatId)
        .orderBy('createdAt')
        .get()
    );
    console.log('PASS 4: Outsider cannot list chat messages');

    // Outsider must not send a message into the chat.
    await assertFails(
      messageRef(outsiderDb, forgedId).set({
        chatId,
        senderId: outsiderUid,
        receiverId: vendorUid,
        content: 'Unauthorized message',
        messageType: 'text',
        isRead: false,
        createdAt: new Date(),
      })
    );
    console.log('PASS 5: Outsider cannot send messages');

    console.log('\nALL 5 CHAT PRIVACY TESTS PASSED');

  } finally {
    try {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();

        await messageRef(db, forgedId).delete();
        await messageRef(db).delete();
        await chatRef(db).delete();
      });
    } finally {
      await env.cleanup();
    }
  }
}

main().catch((error) => {
  console.error('TEST FAILED:', error.message);
  process.exitCode = 1;
});
