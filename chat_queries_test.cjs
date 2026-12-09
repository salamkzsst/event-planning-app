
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
  const vendorDb = env.authenticatedContext(vendorUid).firestore();

  const runId = Date.now().toString();
  const chatId = `security-query-chat-${runId}`;
  const messageId = `security-query-message-${runId}`;

  const chatRef = (db) => db.collection('chats').doc(chatId);
  const messageRef = (db) => db.collection('messages').doc(messageId);

  async function check(label, operation) {
    try {
      await assertSucceeds(operation());
      console.log(`PASS: ${label}`);
      return true;
    } catch (error) {
      console.log(`FAIL: ${label}`);
      console.log(`Reason: ${error.message}`);
      return false;
    }
  }

  try {
    // Create temporary test data.
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();

      await chatRef(db).set({
        customerId: customerUid,
        vendorId: vendorUid,
        participantIds: [customerUid, vendorUid],
        lastMessage: 'Test message',
        lastMessageAt: new Date(),
        createdAt: new Date(),
      });

      await messageRef(db).set({
        chatId,
        senderId: customerUid,
        receiverId: vendorUid,
        content: 'Test message',
        messageType: 'text',
        isRead: false,
        createdAt: new Date(),
      });
    });

    console.log('\n=== CHAT QUERY TESTS ===');

    const chatQueryWorks = await check(
      'Customer lists own chats',
      () => customerDb.collection('chats')
        .where('participantIds', 'array-contains', customerUid)
        .get()
    );

    console.log('\n=== MESSAGE QUERY TESTS ===');

    const messagesQueryWorks = await check(
      'Vendor lists messages using chatId',
      () => vendorDb.collection('messages')
        .where('chatId', '==', chatId)
        .orderBy('createdAt')
        .get()
    );

    const unreadQueryWorks = await check(
      'Vendor lists unread messages',
      () => vendorDb.collection('messages')
        .where('chatId', '==', chatId)
        .where('receiverId', '==', vendorUid)
        .where('isRead', '==', false)
        .limit(400)
        .get()
    );

    console.log('\n=== SUMMARY ===');
    console.log(`Chat query: ${chatQueryWorks ? 'PASS' : 'FAIL'}`);
    console.log(`Messages query: ${messagesQueryWorks ? 'PASS' : 'FAIL'}`);
    console.log(`Unread query: ${unreadQueryWorks ? 'PASS' : 'FAIL'}`);

  } finally {
    try {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        await messageRef(db).delete();
        await chatRef(db).delete();
      });
    } finally {
      await env.cleanup();
    }
  }
}

main().catch((error) => {
  console.error('TEST ERROR:', error.message);
  process.exitCode = 1;
});
