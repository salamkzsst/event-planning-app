
const { setGlobalOptions } =
  require("firebase-functions/v2");

const {
  onDocumentCreated,
  onDocumentUpdated,
} = require("firebase-functions/v2/firestore");

const {
  onCall,
  HttpsError,
} = require("firebase-functions/v2/https");

const logger = require("firebase-functions/logger");
const { getApps, initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getStorage } = require("firebase-admin/storage");

const {
  FieldValue,
} = require("firebase-admin/firestore");

// =========================================
// Firebase initialization
// =========================================

if (!getApps().length) {
  initializeApp();
}

const db = getFirestore();

setGlobalOptions({
  maxInstances: 10,
  region: "us-central1",
});

// =========================================
// Payment Functions
// =========================================

const payments = require("./payments");

exports.getPaymentQuote =
  payments.getPaymentQuote;

exports.processHybridPayment =
  payments.processHybridPayment;

exports.notifyPaymentSuccess =
  payments.notifyPaymentSuccess;

// =========================================
// New booking notification
// =========================================

exports.notifyNewBooking = onDocumentCreated(
  "bookings/{bookingId}",
  async (event) => {
    const booking = event.data?.data();

    if (!booking) {
      logger.warn("Booking data is missing");
      return;
    }

    const bookingId = event.params.bookingId;
    const vendorId = booking.vendorId;

    if (!vendorId) {
      logger.warn("Booking vendorId is missing", {
        bookingId,
      });

      return;
    }

    const vendorDoc = await db
      .collection("vendors")
      .doc(vendorId)
      .get();

    if (!vendorDoc.exists) {
      logger.warn("Vendor not found", {
        bookingId,
        vendorId,
      });

      return;
    }

    const vendorUserId =
      vendorDoc.data()?.userId;

    if (!vendorUserId) {
      logger.warn("Vendor userId is missing", {
        bookingId,
        vendorId,
      });

      return;
    }

    await db
      .collection("notifications")
      .doc(`booking_${bookingId}_created`)
      .set({
        userId: vendorUserId,
        title: "ط·ظ„ط¨ ط­ط¬ط² ط¬ط¯ظٹط¯",
        body:
          "ظˆطµظ„ظƒ ط·ظ„ط¨ ط­ط¬ط² ط¬ط¯ظٹط¯. ظٹط±ط¬ظ‰ ظ…ط±ط§ط¬ط¹ط© ط­ط¬ظˆط²ط§طھظƒ.",
        bookingId: bookingId,
        isRead: false,
        createdAt: FieldValue.serverTimestamp(),
      });

    logger.info("New booking notification created", {
      bookingId,
      vendorUserId,
    });
  }
);

// =========================================
// Booking status notification
// =========================================

exports.notifyBookingStatus = onDocumentUpdated(
  "bookings/{bookingId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();

    if (!before || !after) {
      logger.warn("Booking update data is missing");
      return;
    }

    if (before.status === after.status) {
      return;
    }

    const bookingId = event.params.bookingId;
    const status = after.status;

    let userId;
    let title;
    let body;

    // Vendor accepts the booking.
    // Customer must complete payment.

    if (status === "awaiting_payment") {
      userId = after.customerId;

      title = "طھظ… ظ‚ط¨ظˆظ„ ط·ظ„ط¨ ط­ط¬ط²ظƒ";

      body =
        "ظˆط§ظپظ‚ ظ…ط²ظˆط¯ ط§ظ„ط®ط¯ظ…ط© ط¹ظ„ظ‰ ط·ظ„ط¨ ط­ط¬ط²ظƒ. " +
        "ظٹط±ط¬ظ‰ ط¥طھظ…ط§ظ… ط§ظ„ط¯ظپط¹ ظ„طھط£ظƒظٹط¯ ط§ظ„ط­ط¬ط².";

    // Booking confirmed after payment.

    } else if (status === "confirmed") {
      userId = after.customerId;

      title = "طھظ… طھط£ظƒظٹط¯ ط­ط¬ط²ظƒ";

      if (
        after.paymentStatus === "partially_paid"
      ) {
        body =
          "طھظ… طھط³ط¬ظٹظ„ ط§ظ„ط¹ط±ط¨ظˆظ† ط§ظ„طھط¬ط±ظٹط¨ظٹ " +
          "ظˆطھط£ظƒظٹط¯ ط­ط¬ط²ظƒ ط¨ظ†ط¬ط§ط­.";

      } else if (
        after.paymentStatus === "paid"
      ) {
        body =
          "طھظ… طھط³ط¬ظٹظ„ ظƒط§ظ…ظ„ ط§ظ„ظ…ط¨ظ„ط؛ طھط¬ط±ظٹط¨ظٹظ‹ط§ " +
          "ظˆطھط£ظƒظٹط¯ ط­ط¬ط²ظƒ ط¨ظ†ط¬ط§ط­.";

      } else {
        // Compatibility with older bookings.

        body =
          "ظˆط§ظپظ‚ ظ…ط²ظˆط¯ ط§ظ„ط®ط¯ظ…ط© ط¹ظ„ظ‰ ط·ظ„ط¨ ط­ط¬ط²ظƒ.";
      }

    // Vendor rejects the booking.

    } else if (status === "rejected") {
      userId = after.customerId;

      title = "طھط­ط¯ظٹط« ط·ظ„ط¨ ط§ظ„ط­ط¬ط²";

      body =
        "طھظ… ط±ظپط¶ ط·ظ„ط¨ ط§ظ„ط­ط¬ط² ظ…ظ† ظ…ط²ظˆط¯ ط§ظ„ط®ط¯ظ…ط©.";

    // Customer cancels the booking.

    } else if (status === "cancelled") {
      const vendorId = after.vendorId;

      if (!vendorId) {
        logger.warn(
          "Cancelled booking vendorId is missing",
          { bookingId }
        );

        return;
      }

      const vendorDoc = await db
        .collection("vendors")
        .doc(vendorId)
        .get();

      if (!vendorDoc.exists) {
        logger.warn(
          "Vendor not found for cancellation",
          {
            bookingId,
            vendorId,
          }
        );

        return;
      }

      userId = vendorDoc.data()?.userId;

      title = "طھظ… ط¥ظ„ط؛ط§ط، ط­ط¬ط²";

      body = "ط£ظ„ط؛ظ‰ ط§ظ„ط¹ظ…ظٹظ„ ط·ظ„ط¨ ط§ظ„ط­ط¬ط².";

    } else {
      logger.info(
        "Status does not require notification",
        {
          bookingId,
          status,
        }
      );

      return;
    }

    if (!userId) {
      logger.warn(
        "Notification recipient is missing",
        {
          bookingId,
          status,
        }
      );

      return;
    }

    const notificationRef = db
      .collection("notifications")
      .doc(`booking_${bookingId}_${status}`);

    // Avoid recreating notifications
    // or resetting their read status.

    await db.runTransaction(
      async (transaction) => {
        const notificationDoc =
          await transaction.get(
            notificationRef
          );

        if (notificationDoc.exists) {
          return;
        }

        transaction.create(
          notificationRef,
          {
            userId: userId,
            title: title,
            body: body,
            bookingId: bookingId,
            isRead: false,
            createdAt:
              FieldValue.serverTimestamp(),
          }
        );
      }
    );

    logger.info(
      "Booking status notification processed",
      {
        bookingId,
        status,
        userId,
      }
    );
  }
);

// =========================================
// Secure vendor service deletion
// =========================================

exports.deleteVendorService = onCall(
  async (request) => {
    const uid = request.auth?.uid;

    if (!uid) {
      throw new HttpsError(
        "unauthenticated",
        "ظٹط±ط¬ظ‰ طھط³ط¬ظٹظ„ ط§ظ„ط¯ط®ظˆظ„ ط£ظˆظ„ظ‹ط§"
      );
    }

    const serviceId = request.data?.serviceId;

    if (
      typeof serviceId !== "string" ||
      !serviceId.trim() ||
      serviceId.includes("/") ||
      serviceId === "." ||
      serviceId === ".."
    ) {
      throw new HttpsError(
        "invalid-argument",
        "ظ…ط¹ط±ظپ ط§ظ„ط®ط¯ظ…ط© ط؛ظٹط± طµط§ظ„ط­"
      );
    }

    const userDoc = await db
      .collection("users")
      .doc(uid)
      .get();

    if (
      userDoc.data()?.userType !== "vendor"
    ) {
      throw new HttpsError(
        "permission-denied",
        "ظ‡ط°ظ‡ ط§ظ„ط¹ظ…ظ„ظٹط© ظ…طھط§ط­ط© ظ„ظ…ط²ظˆط¯ظٹ ط§ظ„ط®ط¯ظ…ط§طھ ظپظ‚ط·"
      );
    }

    const serviceRef = db
      .collection("services")
      .doc(serviceId);

    const bookingsQuery = db
      .collection("bookings")
      .where("serviceId", "==", serviceId)
      .limit(1);

    await db.runTransaction(
      async (transaction) => {
        const serviceDoc =
          await transaction.get(serviceRef);

        if (!serviceDoc.exists) {
          throw new HttpsError(
            "not-found",
            "ط§ظ„ط®ط¯ظ…ط© ط؛ظٹط± ظ…ظˆط¬ظˆط¯ط©"
          );
        }

        const service = serviceDoc.data();

        if (
          service.providerId !== uid ||
          service.vendorId !== uid
        ) {
          throw new HttpsError(
            "permission-denied",
            "ظ„ط§ ظٹظ…ظƒظ†ظƒ ط­ط°ظپ ط®ط¯ظ…ط© ظ„ط§ طھظ…ظ„ظƒظ‡ط§"
          );
        }

        const bookings =
          await transaction.get(bookingsQuery);

        if (!bookings.empty) {
          throw new HttpsError(
            "failed-precondition",
            "ظ„ط§ ظٹظ…ظƒظ† ط­ط°ظپ ط®ط¯ظ…ط© ظ…ط±طھط¨ط·ط© ط¨ط­ط¬ظˆط²ط§طھ. " +
            "ظٹظ…ظƒظ†ظƒ ط¥ظٹظ‚ط§ظپ ط¥طھط§ط­طھظ‡ط§."
          );
        }

        transaction.delete(serviceRef);
      }
    );

    let imagesDeleted = true;

    try {
      const bucket =
        getStorage().bucket();

      await bucket.deleteFiles({
        prefix: `services/${uid}/${serviceId}/`,
      });

    } catch (error) {
      imagesDeleted = false;

      logger.error(
        "Service image cleanup failed",
        {
          serviceId,
          uid,
          error: String(error),
        }
      );
    }

    logger.info("Service deleted", {
      serviceId,
      uid,
      imagesDeleted,
    });

    return {
      success: true,
      imagesDeleted: imagesDeleted,
    };
  }
);
