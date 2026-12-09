
const fs = require('node:fs');
const path = require('node:path');

const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const PROJECT_ID = 'demo-meeaad';

async function main() {
  const customerUid = process.env.CUSTOMER_UID;
  const vendorUid = process.env.VENDOR_UID;

  if (!customerUid || !vendorUid || customerUid === vendorUid) {
    throw new Error('Provide different CUSTOMER_UID and VENDOR_UID.');
  }

  const testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: fs.readFileSync(
        path.join(__dirname, 'firestore.rules'),
        'utf8'
      ),
    },
  });

  const customerDb = testEnv.authenticatedContext(customerUid).firestore();
  const vendorDb = testEnv.authenticatedContext(vendorUid).firestore();

  const runId = Date.now().toString();
  const serviceId = `security-service-${runId}`;
  const bookingId = `security-booking-${runId}`;
  const rejectedBookingId = `security-rejected-${runId}`;
  const created = [];

  const serviceRef = (db) => db.collection('services').doc(serviceId);
  const bookingRef = (db, id) => db.collection('bookings').doc(id);

  try {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const customer = await db.collection('users').doc(customerUid).get();
      const vendor = await db.collection('users').doc(vendorUid).get();

      if (
        customer.data()?.userType !== 'customer' ||
        vendor.data()?.userType !== 'vendor'
      ) {
        throw new Error('Expected customer and vendor user accounts.');
      }

      // A matching vendors document is required for booking ownership.
      const vendorProfile = await db.collection('vendors').doc(vendorUid).get();

      if (!vendorProfile.exists ||
          vendorProfile.data()?.userId !== vendorUid) {
        throw new Error(
          'Vendor profile must exist at vendors/{VENDOR_UID} with matching userId.'
        );
      }
    });

    const serviceData = {
      vendorId: vendorUid,
      providerId: vendorUid,
      name: 'Security Test Service',
      description: 'Temporary security test',
      category: 'Catering',
      price: 100,
      location: 'Hail',
      imageUrl: '',
      imageUrls: [],
      isAvailable: true,
      createdAt: new Date(),
      updatedAt: new Date(),
    };

    const bookingData = {
      customerId: customerUid,
      vendorId: vendorUid,
      serviceId,
      eventId: 'security-test-event',
      bookingDate: new Date(Date.now() + 86400000),
      status: 'pending',
      notes: 'Security test',
      totalPrice: 100,
      depositEnabled: false,
      depositPercentage: 0,
      paidAmount: 0,
      remainingAmount: 10000,
      paymentStatus: 'unpaid',
      createdAt: new Date(),
      updatedAt: new Date(),
    };

    // Existing profile tests
    await assertSucceeds(
      customerDb.collection('users').doc(customerUid).get()
    );
    console.log('PASS 1: Customer reads own profile');

    await assertFails(
      customerDb.collection('users').doc(vendorUid).get()
    );
    console.log('PASS 2: Customer cannot read vendor user profile');

    await assertFails(
      customerDb.collection('users').doc(vendorUid)
        .update({ name: 'Unauthorized' })
    );
    console.log('PASS 3: Customer cannot update vendor user profile');

    // Service tests
    await assertFails(
      customerDb.collection('services')
        .doc(`security-denied-${runId}`)
        .set({ ...serviceData, vendorId: customerUid, providerId: customerUid })
    );
    console.log('PASS 4: Customer cannot create services');

    await assertSucceeds(serviceRef(vendorDb).set(serviceData));
    created.push(['services', serviceId]);
    console.log('PASS 5: Vendor creates own service');

    await assertFails(serviceRef(customerDb).update({ price: 1 }));
    console.log('PASS 6: Customer cannot modify vendor service');

    // Booking tests
    await assertSucceeds(
      bookingRef(customerDb, bookingId).set(bookingData)
    );
    created.push(['bookings', bookingId]);
    console.log('PASS 7: Customer creates pending booking');

    await assertFails(
      bookingRef(customerDb, bookingId)
        .update({ status: 'confirmed', updatedAt: new Date() })
    );
    console.log('PASS 8: Customer cannot confirm own booking');

    await assertFails(
      bookingRef(customerDb, bookingId)
        .update({ totalPrice: 1 })
    );
    console.log('PASS 9: Customer cannot change booking price');

    await assertSucceeds(
      bookingRef(vendorDb, bookingId)
        .update({ status: 'awaiting_payment', updatedAt: new Date() })
    );
    console.log('PASS 10: Vendor accepts booking and awaits payment');

    await assertSucceeds(
      bookingRef(customerDb, bookingId)
        .update({ status: 'cancelled', updatedAt: new Date() })
    );
    console.log('PASS 11: Customer cancels unpaid accepted booking');

    await assertFails(
      bookingRef(vendorDb, bookingId)
        .update({ status: 'rejected', updatedAt: new Date() })
    );
    console.log('PASS 12: Vendor cannot reject cancelled booking');

    console.log('\nALL 12 SECURITY TESTS PASSED');

  } finally {
    try {
      await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        for (const [collection, id] of created) {
          await db.collection(collection).doc(id).delete();
        }
      });
    } finally {
      await testEnv.cleanup();
    }
  }
}

main().catch((error) => {
  console.error('TEST FAILED:', error.message);
  process.exitCode = 1;
});
