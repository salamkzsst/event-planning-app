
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

  if (!customerUid || !vendorUid) {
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

  const chatId = `security-chat-${Date.now()}`;
  const chatRef = (db) => db.collection('chats').doc(chatId);

  try {
    const chatData = {
      customerId: customerUid,
      vendorId: vendorUid,
      participantIds: [customerUid, vendorUid],
      lastMessage: '',
      lastMessageAt: null,
      createdAt: new Date(),
    };

    await assertSucceeds(
      chatRef(customerDb).set(chatData)
    );
    console.log('PASS 1: Customer creates chat');

    await assertSucceeds(
      chatRef(vendorDb).get()
    );
    console.log('PASS 2: Vendor reads chat');

    await assertFails(
      chatRef(customerDb).update({
        participantIds: [customerUid],
      })
    );
    console.log('PASS 3: Customer cannot change participants');

    console.log('\nALL 3 CHAT SECURITY TESTS PASSED');

  } finally {
    try {
      await env.withSecurityRulesDisabled(async (ctx) => {
        await chatRef(ctx.firestore()).delete();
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
