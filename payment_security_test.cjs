
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');

async function main() {
  const runId = `payment-test-${Date.now()}`;

  const customerId = `${runId}-customer`;
  const otherCustomerId = `${runId}-other-customer`;
  const vendorId = `${runId}-vendor`;
  const otherVendorId = `${runId}-other-vendor`;

  const paymentId = `${runId}-payment`;
  const allocationId = `${runId}-allocation`;
  const otherAllocationId = `${runId}-other-allocation`;
  const requestId = `${runId}-request`;
  const fakeId = `${runId}-fake`;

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

  const customerDb =
    env.authenticatedContext(customerId).firestore();

  const otherCustomerDb =
    env.authenticatedContext(otherCustomerId).firestore();

  const vendorDb =
    env.authenticatedContext(vendorId).firestore();

  const otherVendorDb =
    env.authenticatedContext(otherVendorId).firestore();

  const anonymousDb =
    env.unauthenticatedContext().firestore();

  let passed = 0;
  let failed = 0;

  async function test(name, action) {
    try {
      await action();
      passed++;
      console.log(`[PASS] ${name}`);
    } catch (error) {
      failed++;
      console.error(`[FAIL] ${name}`);
      console.error(error.message);
    }
  }

  const payment = (db, id = paymentId) =>
    db.collection('payments').doc(id);

  const allocation = (db, id = allocationId) =>
    db.collection('payment_allocations').doc(id);

  const idempotency = (db, id = requestId) =>
    db.collection('payment_idempotency').doc(id);

  // Temporary security-test records only.
  const paymentData = {
    paymentId,
    customerId,
    totalAmount: 200000,
    currency: 'SAR',
    paymentMode: 'combined',
    status: 'succeeded',
    isTest: true,
    createdAt: new Date(),
  };

  const allocationData = {
    allocationId,
    paymentId,
    customerId,
    vendorId,
    amount: 150000,
    currency: 'SAR',
    status: 'succeeded',
    isTest: true,
    createdAt: new Date(),
  };

  const otherAllocationData = {
    ...allocationData,
    allocationId: otherAllocationId,
    vendorId: otherVendorId,
    amount: 50000,
  };

  const cleanupRecords = [
    ['users', customerId],
    ['users', otherCustomerId],
    ['users', vendorId],
    ['users', otherVendorId],
    ['vendors', vendorId],
    ['vendors', otherVendorId],
    ['payments', paymentId],
    ['payments', fakeId],
    ['payment_allocations', allocationId],
    ['payment_allocations', otherAllocationId],
    ['payment_allocations', fakeId],
    ['payment_idempotency', requestId],
    ['payment_idempotency', fakeId],
  ];

  try {
    console.log('\n======================================');
    console.log('MEEAAD - PAYMENT SECURITY TESTS');
    console.log('Firebase Firestore Emulator');
    console.log('======================================\n');

    // Seed isolated test data.
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const batch = db.batch();

      batch.set(db.collection('users').doc(customerId), {
        userType: 'customer',
      });

      batch.set(db.collection('users').doc(otherCustomerId), {
        userType: 'customer',
      });

      batch.set(db.collection('users').doc(vendorId), {
        userType: 'vendor',
      });

      batch.set(db.collection('users').doc(otherVendorId), {
        userType: 'vendor',
      });

      batch.set(db.collection('vendors').doc(vendorId), {
        userId: vendorId,
        businessName: 'Security Test Vendor A',
      });

      batch.set(db.collection('vendors').doc(otherVendorId), {
        userId: otherVendorId,
        businessName: 'Security Test Vendor B',
      });

      batch.set(payment(db), paymentData);
      batch.set(allocation(db), allocationData);

      batch.set(
        allocation(db, otherAllocationId),
        otherAllocationData
      );

      batch.set(idempotency(db), {
        customerId,
        paymentId,
        createdAt: new Date(),
      });

      await batch.commit();
    });

    // =====================================
    // Payment Read Permissions
    // =====================================

    console.log('\n--- Payment Read Permissions ---');

    await test('01 - Customer reads own payment', async () => {
      const result = await assertSucceeds(
        payment(customerDb).get()
      );
      assert.equal(result.data().totalAmount, 200000);
    });

    await test('02 - Other customer cannot read payment', async () => {
      await assertFails(payment(otherCustomerDb).get());
    });

    await test('03 - Vendor cannot read customer payment', async () => {
      await assertFails(payment(vendorDb).get());
    });

    await test('04 - Other vendor cannot read payment', async () => {
      await assertFails(payment(otherVendorDb).get());
    });

    await test('05 - Anonymous user cannot read payment', async () => {
      await assertFails(payment(anonymousDb).get());
    });

    await test('06 - Customer queries own payments', async () => {
      const result = await assertSucceeds(
        customerDb.collection('payments')
          .where('customerId', '==', customerId)
          .get()
      );
      assert.equal(result.size, 1);
    });

    await test('07 - Customer cannot query all payments', async () => {
      await assertFails(
        customerDb.collection('payments').get()
      );
    });

    await test('08 - Other customer cannot query owner payments', async () => {
      await assertFails(
        otherCustomerDb.collection('payments')
          .where('customerId', '==', customerId)
          .get()
      );
    });

    // =====================================
    // Payment Write Protection
    // =====================================

    console.log('\n--- Payment Write Protection ---');

    await test('09 - Customer cannot create payment', async () => {
      await assertFails(
        payment(customerDb, fakeId).set({
          ...paymentData,
          paymentId: fakeId,
        })
      );
    });

    await test('10 - Customer cannot modify payment amount', async () => {
      await assertFails(
        payment(customerDb).update({ totalAmount: 1 })
      );
    });

    await test('11 - Customer cannot modify payment status', async () => {
      await assertFails(
        payment(customerDb).update({ status: 'failed' })
      );
    });

    await test('12 - Customer cannot delete payment', async () => {
      await assertFails(payment(customerDb).delete());
    });

    await test('13 - Vendor cannot create payment', async () => {
      await assertFails(
        payment(vendorDb, fakeId).set(paymentData)
      );
    });

    await test('14 - Vendor cannot modify payment', async () => {
      await assertFails(
        payment(vendorDb).update({ totalAmount: 999999 })
      );
    });

    await test('15 - Vendor cannot delete payment', async () => {
      await assertFails(payment(vendorDb).delete());
    });

    // =====================================
    // Allocation Read Permissions
    // =====================================

    console.log('\n--- Allocation Read Permissions ---');

    await test('16 - Customer reads own allocation', async () => {
      await assertSucceeds(allocation(customerDb).get());
    });

    await test('17 - Vendor reads own allocation', async () => {
      const result = await assertSucceeds(
        allocation(vendorDb).get()
      );
      assert.equal(result.data().amount, 150000);
    });

    await test('18 - Vendor cannot read another vendor allocation', async () => {
      await assertFails(
        allocation(vendorDb, otherAllocationId).get()
      );
    });

    await test('19 - Other vendor cannot read first vendor allocation', async () => {
      await assertFails(
        allocation(otherVendorDb).get()
      );
    });

    await test('20 - Other customer cannot read allocation', async () => {
      await assertFails(
        allocation(otherCustomerDb).get()
      );
    });

    await test('21 - Anonymous user cannot read allocation', async () => {
      await assertFails(
        allocation(anonymousDb).get()
      );
    });

    await test('22 - Vendor queries only own allocations', async () => {
      const result = await assertSucceeds(
        vendorDb.collection('payment_allocations')
          .where('vendorId', '==', vendorId)
          .get()
      );

      assert.equal(result.size, 1);
      assert.equal(result.docs[0].data().amount, 150000);
    });

    await test('23 - Vendor cannot query all allocations', async () => {
      await assertFails(
        vendorDb.collection('payment_allocations').get()
      );
    });

    await test('24 - Customer queries all own allocations', async () => {
      const result = await assertSucceeds(
        customerDb.collection('payment_allocations')
          .where('customerId', '==', customerId)
          .get()
      );

      assert.equal(result.size, 2);

      const total = result.docs.reduce(
        (accumulator, doc) =>
          accumulator + doc.data().amount,
        0
      );

      assert.equal(total, 200000);
    });

    // =====================================
    // Allocation Write Protection
    // =====================================

    console.log('\n--- Allocation Write Protection ---');

    await test('25 - Vendor cannot create allocation', async () => {
      await assertFails(
        allocation(vendorDb, fakeId).set(allocationData)
      );
    });

    await test('26 - Vendor cannot increase received amount', async () => {
      await assertFails(
        allocation(vendorDb).update({ amount: 999999 })
      );
    });

    await test('27 - Vendor cannot delete allocation', async () => {
      await assertFails(allocation(vendorDb).delete());
    });

    await test('28 - Customer cannot create allocation', async () => {
      await assertFails(
        allocation(customerDb, fakeId).set(allocationData)
      );
    });

    await test('29 - Customer cannot modify allocation', async () => {
      await assertFails(
        allocation(customerDb).update({ amount: 1 })
      );
    });

    await test('30 - Customer cannot delete allocation', async () => {
      await assertFails(allocation(customerDb).delete());
    });

    // =====================================
    // Idempotency Protection
    // =====================================

    console.log('\n--- Idempotency Protection ---');

    await test('31 - Customer cannot read idempotency record', async () => {
      await assertFails(idempotency(customerDb).get());
    });

    await test('32 - Vendor cannot read idempotency record', async () => {
      await assertFails(idempotency(vendorDb).get());
    });

    await test('33 - Customer cannot create idempotency record', async () => {
      await assertFails(
        idempotency(customerDb, fakeId).set({
          customerId,
          paymentId,
        })
      );
    });

    await test('34 - Customer cannot modify idempotency record', async () => {
      await assertFails(
        idempotency(customerDb).update({
          paymentId: fakeId,
        })
      );
    });

    await test('35 - Customer cannot delete idempotency record', async () => {
      await assertFails(idempotency(customerDb).delete());
    });

    await test('36 - Anonymous user cannot read idempotency record', async () => {
      await assertFails(idempotency(anonymousDb).get());
    });

    // =====================================
    // Verify Financial Data Integrity
    // =====================================

    console.log('\n--- Financial Data Integrity ---');

    await test('37 - Payment amount remains unchanged', async () => {
      const result = await assertSucceeds(
        payment(customerDb).get()
      );
      assert.equal(result.data().totalAmount, 200000);
      assert.equal(result.data().status, 'succeeded');
    });

    await test('38 - Vendor allocation remains unchanged', async () => {
      const result = await assertSucceeds(
        allocation(vendorDb).get()
      );
      assert.equal(result.data().amount, 150000);
    });

    await test('39 - Second vendor allocation remains unchanged', async () => {
      const result = await assertSucceeds(
        allocation(otherVendorDb, otherAllocationId).get()
      );
      assert.equal(result.data().amount, 50000);
    });

  } finally {
    try {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        const batch = db.batch();

        for (const [collection, id] of cleanupRecords) {
          batch.delete(db.collection(collection).doc(id));
        }

        await batch.commit();
      });

      console.log('\nTemporary test records removed.');
    } finally {
      await env.cleanup();
    }
  }

  const total = passed + failed;
  const rate = total === 0 ? 0 : (passed / total) * 100;

  console.log('\n======================================');
  console.log('PAYMENT SECURITY TEST RESULTS');
  console.log('======================================');
  console.log(`Total tests : ${total}`);
  console.log(`Passed      : ${passed}`);
  console.log(`Failed      : ${failed}`);
  console.log(`Success rate: ${rate.toFixed(2)}%`);
  console.log('======================================');

  if (failed > 0 || total !== 39) {
    process.exitCode = 1;
  } else {
    console.log('ALL PAYMENT SECURITY TESTS PASSED!');
  }
}

main().catch((error) => {
  console.error('Security test execution failed:', error);
  process.exitCode = 1;
});
