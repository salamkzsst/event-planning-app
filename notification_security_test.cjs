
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
    throw new Error('Two different UIDs are required.');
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
  const customerNotificationId = `test-customer-${runId}`;
  const vendorNotificationId = `test-vendor-${runId}`;
  const fakeNotificationId = `test-fake-${runId}`;

  const notificationRef = (db, id) =>
    db.collection('notifications').doc(id);

  try {
    // Seed temporary data without applying rules.
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();

      await notificationRef(db, customerNotificationId).set({
        userId: customerUid,
        title: 'Booking confirmed',
        body: 'Your booking was confirmed.',
        isRead: false,
        createdAt: new Date(),
      });

      await notificationRef(db, vendorNotificationId).set({
        userId: vendorUid,
        title: 'New booking',
        body: 'You have a new booking.',
        isRead: false,
        createdAt: new Date(),
      });
    });

    await assertSucceeds(
      notificationRef(customerDb, customerNotificationId).get()
    );
    console.log('PASS 1: Customer reads own notification');

    await assertFails(
      notificationRef(customerDb, vendorNotificationId).get()
    );
    console.log('PASS 2: Customer cannot read vendor notification');

    await assertSucceeds(
      customerDb.collection('notifications')
        .where('userId', '==', customerUid)
        .orderBy('createdAt', 'desc')
        .get()
    );
    console.log('PASS 3: Customer lists own notifications');

    await assertFails(
      customerDb.collection('notifications')
        .where('userId', '==', vendorUid)
        .get()
    );
    console.log('PASS 4: Customer cannot list vendor notifications');

    await assertSucceeds(
      notificationRef(customerDb, customerNotificationId)
        .update({ isRead: true })
    );
    console.log('PASS 5: Customer marks own notification as read');

    await assertFails(
      notificationRef(customerDb, vendorNotificationId)
        .update({ isRead: true })
    );
    console.log('PASS 6: Customer cannot modify vendor notification');

    await assertFails(
      notificationRef(customerDb, customerNotificationId)
        .update({ title: 'Fake title' })
    );
    console.log('PASS 7: Customer cannot modify notification content');

    await assertFails(
      notificationRef(customerDb, fakeNotificationId).set({
        userId: vendorUid,
        title: 'Fake notification',
        body: 'Unauthorized content',
        isRead: false,
        createdAt: new Date(),
      })
    );
    console.log('PASS 8: Customer cannot create fake notification');

    await assertFails(
      notificationRef(customerDb, vendorNotificationId).delete()
    );
    console.log('PASS 9: Customer cannot delete vendor notification');

    await assertSucceeds(
      notificationRef(customerDb, customerNotificationId).delete()
    );
    console.log('PASS 10: Customer deletes own notification');

    console.log('\nALL 10 NOTIFICATION SECURITY TESTS PASSED');

  } finally {
    try {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();

        await notificationRef(db, customerNotificationId).delete();
        await notificationRef(db, vendorNotificationId).delete();
        await notificationRef(db, fakeNotificationId).delete();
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
