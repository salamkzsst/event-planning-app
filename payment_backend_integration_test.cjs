const { createRequire } = require("node:module");
const requireFromFunctions = createRequire(
  require("node:path").resolve(__dirname, "functions/package.json")
);

const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");

const PROJECT = "demo-meeaad";

// Force local emulator connections.
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:9099";
process.env.GCLOUD_PROJECT = PROJECT;

const { initializeApp, deleteApp } = requireFromFunctions("firebase-admin/app");
const { getFirestore } = requireFromFunctions("firebase-admin/firestore");
const { getAuth } = requireFromFunctions("firebase-admin/auth");

const app = initializeApp({ projectId: PROJECT });

const db = getFirestore(app);
const auth = getAuth(app);

const runId = `payment-test-${randomUUID()}`;
const records = [];
const users = [];
const results = [];

let customer;
let otherCustomer;
let vendorA;
let vendorB;

function id(name) {
  return `${runId}-${name}`;
}

function request(items, key = randomUUID()) {
  return {
    idempotencyKey: key,
    items,
  };
}

function item(bookingId, paymentType) {
  return { bookingId, paymentType };
}

async function save(collection, docId, data) {
  const ref = db.collection(collection).doc(docId);
  records.push(ref);
  await ref.set(data);
  return ref;
}

async function createUser(name, role) {
  const uid = id(name);
  const email = `${uid}@example.com`;
  const password = "TestOnly123456!";

  await auth.createUser({
    uid,
    email,
    password,
  });

  users.push(uid);

  await save("users", uid, {
    name,
    email,
    userType: role,
    createdAt: new Date(),
    updatedAt: new Date(),
  });

  if (role === "vendor") {
    await save("vendors", uid, {
      userId: uid,
      businessName: name,
      createdAt: new Date(),
      updatedAt: new Date(),
    });
  }

  const response = await fetch(
    "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key",
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        email,
        password,
        returnSecureToken: true,
      }),
    }
  );

  const data = await response.json();

  assert.ok(
    data.idToken,
    JSON.stringify(data)
  );

  return {
    uid,
    token: data.idToken,
  };
}

async function call(name, data, token) {
  const headers = {
    "Content-Type": "application/json",
  };

  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  const response = await fetch(
    `http://127.0.0.1:5001/${PROJECT}/us-central1/${name}`,
    {
      method: "POST",
      headers,
      body: JSON.stringify({ data }),
      signal: AbortSignal.timeout(60000),
    }
  );

  const body = await response.json();

  if (body.error) {
    const error = new Error(body.error.message);
    error.code = body.error.status;
    throw error;
  }

  assert.equal(response.ok, true);
  assert.ok(body.result);

  return body.result;
}

async function quote(data, user = customer) {
  return call(
    "getPaymentQuote",
    data,
    user.token
  );
}

async function pay(data, user = customer) {
  return call(
    "processHybridPayment",
    data,
    user.token
  );
}

async function reject(action, code) {
  await assert.rejects(
    action,
    (error) => error.code === code
  );
}

async function booking(name, options = {}) {
  const bookingId = id(name);

  const owner = options.owner || customer;
  const vendor = options.vendor || vendorA;

  const price = options.price ?? 1000;
  const paid = options.paid ?? 0;
  const total = Math.round(price * 100);

  const depositEnabled =
    options.depositEnabled ?? true;

  const depositPercentage = depositEnabled
    ? options.depositPercentage ?? 30
    : 0;

  const serviceId = id(`${name}-service`);

  await save("services", serviceId, {
    vendorId: vendor.uid,
    providerId: vendor.uid,
    name: `Test service ${name}`,
    price,
    isAvailable: true,
    depositEnabled,
    depositPercentage,
    createdAt: new Date(),
    updatedAt: new Date(),
  });

  await save("bookings", bookingId, {
    customerId: owner.uid,
    vendorId: vendor.uid,
    serviceId,
    totalPrice: price,
    bookingDate: new Date(
      Date.now() + 86400000
    ),
    status: options.status ?? "awaiting_payment",
    depositEnabled,
    depositPercentage,
    paidAmount: paid,
    remainingAmount: total - paid,
    paymentStatus:
      paid === 0
        ? "unpaid"
        : paid === total
          ? "paid"
          : "partially_paid",
    createdAt: new Date(),
    updatedAt: new Date(),
  });

  return bookingId;
}

async function readBooking(bookingId) {
  const doc = await db
    .collection("bookings")
    .doc(bookingId)
    .get();

  assert.equal(doc.exists, true);
  return doc.data();
}

async function test(name, action) {
  const number = results.length + 1;

  try {
    await action();

    results.push({ name, passed: true });

    console.log(
      `[PASS] ${number} - ${name}`
    );
  } catch (error) {
    results.push({ name, passed: false });

    console.error(
      `[FAIL] ${number} - ${name}`
    );

    console.error(error);
  }
}

async function main() {
  console.log("====================================");
  console.log("MEEAAD - BACKEND INTEGRATION TESTS");
  console.log("Firebase Emulator Suite");
  console.log("====================================");

  customer = await createUser(
    "customer",
    "customer"
  );

  otherCustomer = await createUser(
    "other-customer",
    "customer"
  );

  vendorA = await createUser(
    "vendor-a",
    "vendor"
  );

  vendorB = await createUser(
    "vendor-b",
    "vendor"
  );

  const fullId = await booking("full");

  const depositId = await booking("deposit", {
    price: 5000,
    depositPercentage: 30,
  });

  const pendingId = await booking("pending", {
    status: "pending",
  });

  const foreignId = await booking("foreign", {
    owner: otherCustomer,
  });

  const disabledId = await booking("disabled", {
    depositEnabled: false,
  });

  console.log("\n--- Authentication ---");

  await test("Unauthenticated quote rejected", async () => {
    await reject(
      () => call(
        "getPaymentQuote",
        request([item(fullId, "full")])
      ),
      "UNAUTHENTICATED"
    );
  });

  await test("Unauthenticated payment rejected", async () => {
    await reject(
      () => call(
        "processHybridPayment",
        request([item(fullId, "full")])
      ),
      "UNAUTHENTICATED"
    );
  });

  await test("Vendor cannot execute customer payment", async () => {
    await reject(
      () => pay(
        request([item(fullId, "full")]),
        vendorA
      ),
      "PERMISSION_DENIED"
    );
  });

  await test("Customer cannot quote another customer's booking", async () => {
    await reject(
      () => quote(
        request([item(foreignId, "full")])
      ),
      "PERMISSION_DENIED"
    );
  });

  await test("Customer cannot pay another customer's booking", async () => {
    await reject(
      () => pay(
        request([item(foreignId, "full")])
      ),
      "PERMISSION_DENIED"
    );
  });

  console.log("\n--- Request Validation ---");

  await test("Empty payment request rejected", async () => {
    await reject(
      () => quote(request([])),
      "INVALID_ARGUMENT"
    );
  });

  await test("Invalid payment type rejected", async () => {
    await reject(
      () => quote(
        request([item(fullId, "invalid")])
      ),
      "INVALID_ARGUMENT"
    );
  });

  await test("Duplicate booking rejected", async () => {
    await reject(
      () => quote(
        request([
          item(fullId, "full"),
          item(fullId, "deposit"),
        ])
      ),
      "INVALID_ARGUMENT"
    );
  });

  await test("Invalid idempotency key rejected", async () => {
    await reject(
      () => quote(
        request(
          [item(fullId, "full")],
          "invalid key!"
        )
      ),
      "INVALID_ARGUMENT"
    );
  });

  await test("Missing booking rejected", async () => {
    await reject(
      () => quote(
        request([item(id("missing"), "full")])
      ),
      "NOT_FOUND"
    );
  });

  console.log("\n--- Payment Quotes ---");

  await test("Full payment quote is correct", async () => {
    const result = await quote(
      request([item(fullId, "full")])
    );

    assert.equal(result.success, true);
    assert.equal(result.totalAmount, 100000);
    assert.equal(result.currency, "SAR");
    assert.equal(result.paymentMode, "individual");
    assert.equal(result.isTest, true);
  });

  await test("30 percent deposit quote is correct", async () => {
    const result = await quote(
      request([item(depositId, "deposit")])
    );

    assert.equal(result.totalAmount, 150000);
    assert.equal(
      result.items[0].remainingAmount,
      350000
    );
  });

  await test("Pending booking cannot be paid", async () => {
    await reject(
      () => pay(
        request([item(pendingId, "full")])
      ),
      "FAILED_PRECONDITION"
    );
  });

  await test("Unsupported deposit rejected", async () => {
    await reject(
      () => quote(
        request([item(disabledId, "deposit")])
      ),
      "FAILED_PRECONDITION"
    );
  });

  await test("Client-side amount manipulation ignored", async () => {
    const result = await quote(
      request([
        {
          bookingId: fullId,
          paymentType: "full",
          amount: 1,
        },
      ])
    );

    assert.equal(result.totalAmount, 100000);
  });

  console.log("\n--- Individual Payment ---");

  const fullRequest = request([
    item(fullId, "full"),
  ]);

  let fullResult;

  await test("Full payment succeeds", async () => {
    fullResult = await pay(fullRequest);

    assert.equal(fullResult.success, true);
    assert.equal(fullResult.status, "succeeded");
    assert.equal(fullResult.totalAmount, 100000);
    assert.equal(fullResult.isTest, true);
    assert.ok(fullResult.paymentId);
  });

  await test("Full payment updates booking correctly", async () => {
    const data = await readBooking(fullId);

    assert.equal(data.status, "confirmed");
    assert.equal(data.paymentStatus, "paid");
    assert.equal(data.paidAmount, 100000);
    assert.equal(data.remainingAmount, 0);
    assert.equal(
      data.lastPaymentId,
      fullResult.paymentId
    );
  });

  await test("Payment document is persisted", async () => {
    const doc = await db
      .collection("payments")
      .doc(fullResult.paymentId)
      .get();

    assert.equal(doc.exists, true);
    assert.equal(doc.data().totalAmount, 100000);
    assert.equal(doc.data().customerId, customer.uid);
    assert.equal(doc.data().isTest, true);
  });

  await test("Repeated request returns same payment", async () => {
    const result = await pay(fullRequest);

    assert.equal(
      result.paymentId,
      fullResult.paymentId
    );

    assert.equal(
      result.transactionId,
      fullResult.transactionId
    );
  });

  await test("Reused key with different request rejected", async () => {
    await reject(
      () => pay(
        request(
          [item(depositId, "deposit")],
          fullRequest.idempotencyKey
        )
      ),
      "ALREADY_EXISTS"
    );
  });

  await test("Fully paid booking cannot be charged again", async () => {
    await reject(
      () => pay(
        request([item(fullId, "full")])
      ),
      "FAILED_PRECONDITION"
    );
  });

  console.log("\n--- Deposit and Remaining Payment ---");

  await test("Deposit payment succeeds", async () => {
    const result = await pay(
      request([item(depositId, "deposit")])
    );

    assert.equal(result.totalAmount, 150000);

    const data = await readBooking(depositId);

    assert.equal(data.status, "confirmed");
    assert.equal(data.paymentStatus, "partially_paid");
    assert.equal(data.paidAmount, 150000);
    assert.equal(data.remainingAmount, 350000);
  });

  await test("Second deposit rejected", async () => {
    await reject(
      () => pay(
        request([item(depositId, "deposit")])
      ),
      "FAILED_PRECONDITION"
    );
  });

  await test("Remaining payment quote is correct", async () => {
    const result = await quote(
      request([item(depositId, "remaining")])
    );

    assert.equal(result.totalAmount, 350000);
  });

  await test("Remaining payment completes booking", async () => {
    await pay(
      request([item(depositId, "remaining")])
    );

    const data = await readBooking(depositId);

    assert.equal(data.paymentStatus, "paid");
    assert.equal(data.paidAmount, 500000);
    assert.equal(data.remainingAmount, 0);
  });

  console.log("\n--- Combined Payment ---");

  const combinedA = await booking("combined-a", {
    price: 5000,
    vendor: vendorA,
  });

  const combinedB = await booking("combined-b", {
    price: 1500,
    vendor: vendorB,
  });

  const combinedC = await booking("combined-c", {
    price: 2000,
    vendor: vendorA,
    depositPercentage: 50,
  });

  const combinedRequest = request([
    item(combinedA, "deposit"),
    item(combinedB, "full"),
    item(combinedC, "deposit"),
  ]);

  let combinedResult;

  await test("Combined mixed quote totals 4000 SAR", async () => {
    const result = await quote(combinedRequest);

    assert.equal(result.totalAmount, 400000);
    assert.equal(result.paymentMode, "combined");
    assert.equal(result.items.length, 3);
  });

  await test("Combined payment succeeds", async () => {
    combinedResult = await pay(combinedRequest);

    assert.equal(combinedResult.totalAmount, 400000);
    assert.equal(combinedResult.paymentMode, "combined");
  });

  await test("Combined booking balances are correct", async () => {
    const a = await readBooking(combinedA);
    const b = await readBooking(combinedB);
    const c = await readBooking(combinedC);

    assert.equal(a.paidAmount, 150000);
    assert.equal(a.remainingAmount, 350000);

    assert.equal(b.paidAmount, 150000);
    assert.equal(b.remainingAmount, 0);

    assert.equal(c.paidAmount, 100000);
    assert.equal(c.remainingAmount, 100000);
  });

  await test("Vendor allocations are correct", async () => {
    const docs = await db
      .collection("payment_allocations")
      .where(
        "paymentId",
        "==",
        combinedResult.paymentId
      )
      .get();

    assert.equal(docs.size, 3);

    const allocations = docs.docs.map(
      (doc) => doc.data()
    );

    const sumFor = (uid) =>
      allocations
        .filter((a) => a.vendorId === uid)
        .reduce((sum, a) => sum + a.amount, 0);

    assert.equal(sumFor(vendorA.uid), 250000);
    assert.equal(sumFor(vendorB.uid), 150000);
  });

  console.log("\n--- Atomic Transaction Integrity ---");

  const atomicId = await booking("atomic");

  await test("Invalid combined payment is rejected atomically", async () => {
    await reject(
      () => pay(
        request([
          item(atomicId, "full"),
          item(pendingId, "full"),
        ])
      ),
      "FAILED_PRECONDITION"
    );

    const data = await readBooking(atomicId);

    assert.equal(data.paidAmount, 0);
    assert.equal(data.paymentStatus, "unpaid");
    assert.equal(data.status, "awaiting_payment");
  });

  console.log("\n--- Concurrent Requests ---");

  const concurrentId = await booking("concurrent");

  await test("Concurrent identical requests create one payment", async () => {
    const data = request([
      item(concurrentId, "full"),
    ]);

    const [first, second] = await Promise.all([
      pay(data),
      pay(data),
    ]);

    assert.equal(first.paymentId, second.paymentId);

    const state = await readBooking(concurrentId);

    assert.equal(state.paidAmount, 100000);
    assert.equal(state.remainingAmount, 0);

    const docs = await db
      .collection("payments")
      .where("bookingIds", "array-contains", concurrentId)
      .get();

    assert.equal(docs.size, 1);
  });

  console.log("\n--- Payment Notifications ---");

  await test("Customer payment notification exists", async () => {
    const docs = await db
      .collection("notifications")
      .where(
        "paymentId",
        "==",
        combinedResult.paymentId
      )
      .get();

    const matches = docs.docs
      .map((doc) => doc.data())
      .filter(
        (n) =>
          n.userId === customer.uid &&
          n.type === "payment_success"
      );

    assert.equal(matches.length, 1);
    assert.equal(matches[0].isTest, true);
    assert.equal(matches[0].isRead, false);
  });

  await test("Each vendor receives only its allocated amount", async () => {
    const docs = await db
      .collection("notifications")
      .where(
        "paymentId",
        "==",
        combinedResult.paymentId
      )
      .get();

    const notifications = docs.docs
      .map((doc) => doc.data())
      .filter((n) => n.type === "payment_received");

    assert.equal(notifications.length, 2);

    const a = notifications.find(
      (n) => n.userId === vendorA.uid
    );

    const b = notifications.find(
      (n) => n.userId === vendorB.uid
    );

    assert.ok(a);
    assert.ok(b);

    assert.ok(a.body.includes("2500.00"));
    assert.ok(b.body.includes("1500.00"));

    assert.ok(!a.body.includes("4000.00"));
    assert.ok(!b.body.includes("4000.00"));
  });

  await test("Repeated payment does not duplicate notifications", async () => {
    await pay(combinedRequest);

    const docs = await db
      .collection("notifications")
      .where(
        "paymentId",
        "==",
        combinedResult.paymentId
      )
      .get();

    assert.equal(docs.size, 3);
  });
}

async function cleanup() {
  // Remove only documents belonging to this test run.
  for (const uid of users) {
    for (const [collection, field] of [
      ["payments", "customerId"],
      ["payment_allocations", "customerId"],
      ["payment_idempotency", "customerId"],
      ["notifications", "userId"],
    ]) {
      const docs = await db
        .collection(collection)
        .where(field, "==", uid)
        .get();

      for (const doc of docs.docs) {
        await doc.ref.delete();
      }
    }
  }

  for (const ref of records.reverse()) {
    await ref.delete();
  }

  for (const uid of users) {
    await auth.deleteUser(uid);
  }

  console.log("\nTemporary test records removed.");
}

async function run() {
  try {
    await main();
  } catch (error) {
    console.error("Test execution error:", error);
    process.exitCode = 1;
  } finally {
    try {
      await cleanup();
    } catch (error) {
      console.error("Cleanup error:", error);
      process.exitCode = 1;
    }

    const passed = results.filter(
      (result) => result.passed
    ).length;

    const failed = results.length - passed;

    console.log("\n====================================");
    console.log("BACKEND INTEGRATION TEST RESULTS");
    console.log("====================================");
    console.log(`Total tests : ${results.length}`);
    console.log(`Passed      : ${passed}`);
    console.log(`Failed      : ${failed}`);

    console.log(
      `Success rate: ${
        results.length
          ? ((passed / results.length) * 100).toFixed(2)
          : "0.00"
      }%`
    );

    console.log("====================================");

    if (failed || results.length !== 34) {
      process.exitCode = 1;
    } else if (!process.exitCode) {
      console.log("ALL BACKEND INTEGRATION TESTS PASSED!");
    }

    await deleteApp(app);
  }
}

run().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
