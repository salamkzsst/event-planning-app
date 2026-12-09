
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

  const runId = Date.now();
  const chatId = `security-chat-${runId}`;
  const messageId = `security-message-${runId}`;

  const chatRef = (db) => db.collection('chats').doc(chatId);
  const messageRef = (db) => db.collection('messages').doc(messageId);

  try {
    await assertSucceeds(chatRef(customerDb).set({
      customerId: customerUid,
      vendorId: vendorUid,
      participantIds: [customerUid, vendorUid],
      lastMessage: '',
      lastMessageAt: null,
      createdAt: new Date(),
    }));
    console.log('PASS 1: Customer creates chat');

    const now = new Date();

    const batch = customerDb.batch();

    batch.set(messageRef(customerDb), {
      chatId,
      senderId: customerUid,
      receiverId: vendorUid,
      content: 'Hello from security test',
      messageType: 'text',
      isRead: false,
      createdAt: now,
    });

    batch.update(chatRef(customerDb), {
      lastMessage: 'Hello from security test',
      lastMessageAt: now,
    });

    await assertSucceeds(batch.commit());
    console.log('PASS 2: Customer sends message with batch');

    await assertSucceeds(messageRef(vendorDb).get());
    console.log('PASS 3: Vendor reads message');

    await assertFails(messageRef(vendorDb).update({
      content: 'Modified message',
    }));
    console.log('PASS 4: Vendor cannot modify message content');

    await assertFails(
      vendorDb.collection('messages')
        .doc(`security-forged-${runId}`)
        .set({
          chatId,
          senderId: customerUid,
          receiverId: vendorUid,
          content: 'Forged message',
          messageType: 'text',
          isRead: false,
          createdAt: new Date(),
        })
    );
    console.log('PASS 5: Vendor cannot impersonate customer');

    await assertSucceeds(messageRef(vendorDb).update({
      isRead: true,
    }));
    console.log('PASS 6: Receiver marks message as read');

    console.log('\nALL 6 MESSAGE SECURITY TESTS PASSED');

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
  console.error('TEST FAILED:', error.message);
  process.exitCode = 1;
});
