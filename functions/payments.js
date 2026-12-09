
const { onCall, HttpsError } =
require("firebase-functions/v2/https");

const { onDocumentCreated } =
require("firebase-functions/v2/firestore");

const { getFirestore, FieldValue } =
require("firebase-admin/firestore");

const { createHash } = require("node:crypto");

const REGION = "us-central1";
const CURRENCY = "SAR";
const MAX_ITEMS = 50;

const PAYMENT_TYPES = new Set([
"deposit",
"full",
"remaining",
]);

function db() {
return getFirestore();
}

// =========================================
// Authentication
// =========================================

function requireUser(request) {
const uid = request.auth?.uid;

if (!uid) {
throw new HttpsError(
"unauthenticated",
"يرجى تسجيل الدخول أولًا."
);
}

return uid;
}

function requireCustomer(snapshot) {
if (
!snapshot.exists ||
snapshot.data()?.userType !== "customer"
) {
throw new HttpsError(
"permission-denied",
"الدفع متاح للعملاء فقط."
);
}
}

// =========================================
// Request validation
// =========================================

function validId(value) {
return (
typeof value === "string" &&
value.length > 0 &&
value.length <= 128 &&
value.trim() === value &&
!value.includes("/") &&
value !== "." &&
value !== ".." &&
!/^__.*__$/.test(value)
);
}

function validateRequest(data) {
if (
!data ||
typeof data !== "object" ||
Array.isArray(data)
) {
throw new HttpsError(
"invalid-argument",
"طلب الدفع غير صالح."
);
}

const { idempotencyKey, items } = data;

if (
typeof idempotencyKey !== "string" ||
!/^[A-Za-z0-9_-]{1,128}$/.test(
idempotencyKey
)
) {
throw new HttpsError(
"invalid-argument",
"معرف العملية غير صالح."
);
}

if (
!Array.isArray(items) ||
items.length === 0 ||
items.length > MAX_ITEMS
) {
throw new HttpsError(
"invalid-argument",
"عدد الحجوزات غير صالح."
);
}

const seen = new Set();

const normalizedItems = items.map((item) => {
if (
!item ||
typeof item !== "object" ||
Array.isArray(item) ||
!validId(item.bookingId) ||
!PAYMENT_TYPES.has(item.paymentType)
) {
throw new HttpsError(
"invalid-argument",
"بيانات الحجز أو نوع الدفع غير صالحة."
);
}

if (seen.has(item.bookingId)) {
throw new HttpsError(
"invalid-argument",
"لا يمكن تكرار الحجز في العملية نفسها."
);
}

seen.add(item.bookingId);

return {
bookingId: item.bookingId,
paymentType: item.paymentType,
};
});

return {
idempotencyKey,
items: normalizedItems,
};
}

// =========================================
// Idempotency protection
// =========================================

function hash(value) {
return createHash("sha256")
    .update(value)
    .digest("hex");
}

function requestFingerprint(items) {
const sorted = [...items].sort((a, b) => {
if (a.bookingId < b.bookingId) return -1;
if (a.bookingId > b.bookingId) return 1;
return 0;
});

return hash(JSON.stringify(sorted));
}

function idempotencyDocumentId(uid, key) {
return hash(JSON.stringify([uid, key]));
}

// =========================================
// Payment calculations
// All monetary amounts are in halalas
// =========================================

function invalidBooking(message) {
throw new HttpsError(
"failed-precondition",
message
);
}

function calculatePayment(
booking,
bookingId,
paymentType,
uid
) {
if (booking.customerId !== uid) {
throw new HttpsError(
"permission-denied",
"لا يمكنك الدفع لحجز لا تملكه."
);
}

if (
!validId(booking.vendorId) ||
!validId(booking.serviceId)
) {
invalidBooking(
"بيانات مزود الخدمة غير صالحة."
);
}

// totalPrice is stored in SAR.
if (
typeof booking.totalPrice !== "number" ||
!Number.isFinite(booking.totalPrice)
) {
invalidBooking("سعر الحجز غير صالح.");
}

const totalAmount = Math.round(
booking.totalPrice * 100
);

if (
!Number.isSafeInteger(totalAmount) ||
totalAmount <= 0
) {
invalidBooking("قيمة الحجز غير صالحة.");
}

// New payment-enabled bookings must contain
// an initialized financial snapshot.
const previousPaidAmount = booking.paidAmount;
const paymentStatus = booking.paymentStatus;

if (
!Number.isSafeInteger(previousPaidAmount) ||
previousPaidAmount < 0 ||
previousPaidAmount > totalAmount
) {
invalidBooking(
"البيانات المالية للحجز غير صالحة."
);
}

const remaining =
totalAmount - previousPaidAmount;

if (booking.remainingAmount !== remaining) {
invalidBooking(
"المبلغ المتبقي غير متوافق مع سجل الحجز."
);
}

const expectedStatus =
remaining === 0
? "paid"
    : previousPaidAmount === 0
? "unpaid"
    : "partially_paid";

if (paymentStatus !== expectedStatus) {
invalidBooking(
"حالة الدفع غير متوافقة مع سجل الحجز."
);
}

if (remaining <= 0) {
invalidBooking(
"تم سداد قيمة هذا الحجز مسبقًا."
);
}

let amount;

switch (paymentType) {
case "full": {
if (
booking.status !== "awaiting_payment" ||
paymentStatus !== "unpaid" ||
previousPaidAmount !== 0
) {
invalidBooking(
"الحجز غير مؤهل للدفع الكامل."
);
}

amount = remaining;
break;
}

case "deposit": {
if (
booking.status !== "awaiting_payment" ||
paymentStatus !== "unpaid" ||
previousPaidAmount !== 0
) {
invalidBooking(
"الحجز غير مؤهل لدفع العربون."
);
}

if (booking.depositEnabled !== true) {
invalidBooking(
"هذه الخدمة لا تدعم دفع العربون."
);
}

const percentage =
booking.depositPercentage;

if (
!Number.isInteger(percentage) ||
percentage < 1 ||
percentage > 99
) {
invalidBooking(
"نسبة العربون غير صالحة."
);
}

// Integer arithmetic avoids rounding errors.
amount = Number(
(
BigInt(totalAmount) *
BigInt(percentage) +
50n
) / 100n
);

if (amount <= 0 || amount >= remaining) {
invalidBooking(
"قيمة العربون غير صالحة."
);
}

break;
}

case "remaining": {
if (
booking.status !== "confirmed" ||
paymentStatus !== "partially_paid" ||
previousPaidAmount <= 0
) {
invalidBooking(
"الحجز غير مؤهل لسداد المتبقي."
);
}

amount = remaining;
break;
}

default:
throw new HttpsError(
"invalid-argument",
"نوع الدفع غير صالح."
);
}

if (
!Number.isSafeInteger(amount) ||
amount <= 0 ||
amount > remaining
) {
invalidBooking(
"المبلغ المطلوب دفعه غير صالح."
);
}

return {
bookingId,
vendorId: booking.vendorId,
serviceId: booking.serviceId,
paymentType,
totalAmount,
previousPaidAmount,
amount,
remainingAmount: remaining - amount,
};
}

function calculateTotal(items) {
const total = items.reduce(
(sum, item) => sum + item.amount,
0
);

if (
!Number.isSafeInteger(total) ||
total <= 0
) {
invalidBooking(
"إجمالي عملية الدفع غير صالح."
);
}

return total;
}

function paymentMode(items) {
return items.length === 1
? "individual"
    : "combined";
}

// =========================================
// Payment quote
// =========================================

exports.getPaymentQuote = onCall(
{ region: REGION },
async (request) => {
const uid = requireUser(request);
const { items } = validateRequest(
request.data
);

const database = db();

const userRef = database
    .collection("users")
    .doc(uid);

const bookingRefs = items.map((item) =>
database
    .collection("bookings")
    .doc(item.bookingId)
);

const snapshots = await database.getAll(
userRef,
...bookingRefs
);

requireCustomer(snapshots[0]);

const allocations = items.map(
(item, index) => {
const snapshot = snapshots[index + 1];

if (!snapshot.exists) {
throw new HttpsError(
"not-found",
"أحد الحجوزات غير موجود."
);
}

return calculatePayment(
snapshot.data(),
item.bookingId,
item.paymentType,
uid
);
}
);

return {
success: true,
currency: CURRENCY,
paymentMode: paymentMode(allocations),
totalAmount: calculateTotal(allocations),
items: allocations,
isTest: true,
};
}
);

// =========================================
// Process simulated hybrid payment
// =========================================

exports.processHybridPayment = onCall(
{ region: REGION },
async (request) => {
const uid = requireUser(request);

const {
idempotencyKey,
items,
} = validateRequest(request.data);

const database = db();

const fingerprint =
requestFingerprint(items);

const userRef = database
    .collection("users")
    .doc(uid);

const idempotencyRef = database
    .collection("payment_idempotency")
    .doc(
idempotencyDocumentId(
uid,
idempotencyKey
)
);

const paymentRef = database
    .collection("payments")
    .doc();

const paymentId = paymentRef.id;

const transactionId =
`TEST-${paymentId}`;

const bookingRefs = items.map((item) =>
database
    .collection("bookings")
    .doc(item.bookingId)
);

return database.runTransaction(
async (transaction) => {
// All reads must happen before writes.

const userSnapshot =
await transaction.get(userRef);

requireCustomer(userSnapshot);

const existingRequest =
await transaction.get(
idempotencyRef
);

if (existingRequest.exists) {
const existing =
existingRequest.data();

if (
existing.customerId !== uid ||
existing.fingerprint !== fingerprint
) {
throw new HttpsError(
"already-exists",
"معرف العملية مستخدم لطلب مختلف."
);
}

return existing.response;
}

const bookingSnapshots =
await transaction.getAll(
...bookingRefs
);

const allocations = items.map(
(item, index) => {
const snapshot =
bookingSnapshots[index];

if (!snapshot.exists) {
throw new HttpsError(
"not-found",
"أحد الحجوزات غير موجود."
);
}

return calculatePayment(
snapshot.data(),
item.bookingId,
item.paymentType,
uid
);
}
);

const totalAmount =
calculateTotal(allocations);

const mode = paymentMode(allocations);

const now =
FieldValue.serverTimestamp();

// atomicPaymentNotifications

const vendorGroups = new Map();

for (const item of allocations) {
  if (!vendorGroups.has(item.vendorId)) {
    vendorGroups.set(item.vendorId, {
      amount: 0,
      bookingIds: [],
    });
  }

  const group = vendorGroups.get(item.vendorId);

  group.amount += item.amount;
  group.bookingIds.push(item.bookingId);
}

const vendorIds = [...vendorGroups.keys()];

const vendorRefs = vendorIds.map((vendorId) =>
  database.collection("vendors").doc(vendorId)
);

const vendorSnapshots = await transaction.getAll(
  ...vendorRefs
);

const atomicNotifications = [
  {
    id: hash(
      JSON.stringify([
        paymentId,
        "customer",
        uid,
      ])
    ),
    data: {
      userId: uid,
      type: "payment_success",
      paymentId,
      bookingId:
        allocations.length === 1
          ? allocations[0].bookingId
          : "",
      title: "تم الدفع التجريبي بنجاح",
      body:
        `تم تسجيل دفعة تجريبية بقيمة ` +
        `${formatSAR(totalAmount)} ريال سعودي.`,
      isRead: false,
      isTest: true,
    },
  },
];

vendorIds.forEach((vendorId, index) => {
  const snapshot = vendorSnapshots[index];

  const vendorUserId = snapshot.data()?.userId;

  if (!snapshot.exists || !validId(vendorUserId)) {
    throw new HttpsError(
      "failed-precondition",
      "تعذر التحقق من حساب مزود الخدمة."
    );
  }

  const group = vendorGroups.get(vendorId);

  atomicNotifications.push({
    id: hash(
      JSON.stringify([
        paymentId,
        "vendor",
        vendorId,
      ])
    ),
    data: {
      userId: vendorUserId,
      type: "payment_received",
      paymentId,
      bookingId:
        group.bookingIds.length === 1
          ? group.bookingIds[0]
          : "",
      title: "تم تسجيل دفعة تجريبية",
      body:
        `تم تسجيل دفعة بقيمة ` +
        `${formatSAR(group.amount)} ` +
        `ريال سعودي لحجوزات خدماتك.`,
      isRead: false,
      isTest: true,
    },
  });
});

// All required reads are complete.

for (const notification of atomicNotifications) {
  const notificationRef = database
    .collection("notifications")
    .doc(`payment_${notification.id}`);

  transaction.create(notificationRef, {
    ...notification.data,
    createdAt: now,
  });
}

// Create the main payment record.

transaction.create(paymentRef, {
paymentId,
customerId: uid,
transactionId,
idempotencyKey,
currency: CURRENCY,
paymentMode: mode,
status: "succeeded",
bookingIds: allocations.map(
(item) => item.bookingId
),
items: allocations,
totalAmount,
createdAt: now,
updatedAt: now,
isTest: true,
});

// Create allocations and update bookings.

allocations.forEach((item, index) => {
const allocationId = hash(
JSON.stringify([
paymentId,
item.bookingId,
])
);

const allocationRef = database
    .collection("payment_allocations")
    .doc(allocationId);

const paidAmount =
item.previousPaidAmount +
item.amount;

const paymentStatus =
item.remainingAmount === 0
? "paid"
    : "partially_paid";

transaction.create(
allocationRef,
{
allocationId,
paymentId,
bookingId: item.bookingId,
vendorId: item.vendorId,
customerId: uid,
serviceId: item.serviceId,
paymentType: item.paymentType,
amount: item.amount,
totalAmount: item.totalAmount,
remainingAmount:
item.remainingAmount,
currency: CURRENCY,
status: "succeeded",
createdAt: now,
isTest: true,
}
);

transaction.update(
bookingRefs[index],
{
paidAmount,
remainingAmount:
item.remainingAmount,
paymentStatus,
lastPaymentId: paymentId,
paymentUpdatedAt: now,
status: "confirmed",
updatedAt: now,
}
);
});

const response = {
success: true,
paymentId,
transactionId,
totalAmount,
currency: CURRENCY,
paymentMode: mode,
status: "succeeded",
isTest: true,
};

// Store the response atomically.
// Repeated requests return this result.

transaction.create(
idempotencyRef,
{
customerId: uid,
idempotencyKey,
fingerprint,
paymentId,
response,
createdAt: now,
}
);

return response;
}
);
}
);

// =========================================
// Payment success notifications
// =========================================

function formatSAR(halalas) {
return (halalas / 100).toFixed(2);
}

exports.notifyPaymentSuccess =
onDocumentCreated(
{
document: "payments/{paymentId}",
region: REGION,
retry: true,
},
async (event) => {
const payment = event.data?.data();

if (
!payment ||
payment.status !== "succeeded" ||
payment.isTest !== true ||
!Array.isArray(payment.items) ||
payment.items.length === 0
) {
return;
}

const database = db();
const paymentId = event.params.paymentId;

const notifications = [];

notifications.push({
id: hash(
JSON.stringify([
paymentId,
"customer",
payment.customerId,
])
),
data: {
userId: payment.customerId,
type: "payment_success",
paymentId,
bookingId:
payment.items.length === 1
? payment.items[0].bookingId
    : "",
title: "تم الدفع التجريبي بنجاح",
body:
`تم تسجيل دفعة تجريبية بقيمة ` +
`${formatSAR(payment.totalAmount)} ` +
`ريال سعودي.`,
isRead: false,
isTest: true,
},
});

const vendors = new Map();

for (const item of payment.items) {
if (!vendors.has(item.vendorId)) {
vendors.set(item.vendorId, {
amount: 0,
bookingIds: [],
});
}

const entry = vendors.get(
item.vendorId
);

entry.amount += item.amount;
entry.bookingIds.push(item.bookingId);
}

for (const [vendorId, entry] of vendors) {
const vendorDoc = await database
    .collection("vendors")
    .doc(vendorId)
    .get();

const vendorUserId =
vendorDoc.data()?.userId;

if (!vendorUserId) continue;

notifications.push({
id: hash(
JSON.stringify([
paymentId,
"vendor",
vendorId,
])
),
data: {
userId: vendorUserId,
type: "payment_received",
paymentId,
bookingId:
entry.bookingIds.length === 1
? entry.bookingIds[0]
    : "",
title: "تم تسجيل دفعة تجريبية",
body:
`تم تسجيل دفعة بقيمة ` +
`${formatSAR(entry.amount)} ` +
`ريال سعودي لحجوزات خدماتك.`,
isRead: false,
isTest: true,
},
});
}

const refs = notifications.map(
(notification) =>
database
    .collection("notifications")
    .doc(`payment_${notification.id}`)
);

// Prevent duplicate notifications
// without resetting existing isRead values.

await database.runTransaction(
async (transaction) => {
const snapshots =
await transaction.getAll(...refs);

notifications.forEach(
(notification, index) => {
if (!snapshots[index].exists) {
transaction.create(
refs[index],
{
...notification.data,
createdAt:
FieldValue.serverTimestamp(),
}
);
}
}
);
}
);
}
);
