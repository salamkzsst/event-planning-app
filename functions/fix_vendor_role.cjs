
"use strict";

const admin = require("firebase-admin");

const projectId = "event-planning-app-8d7e6";
const vendorUid = "FSJtpjjo0qgnHdzwOWCVsFSfkXS3";

if (process.env.FIRESTORE_EMULATOR_HOST !== "127.0.0.1:8080") {
  console.error("STOP: Firestore Emulator is not configured.");
  process.exit(1);
}

admin.initializeApp({ projectId });

async function main() {
  const db = admin.firestore();

  const userRef = db.collection("users").doc(vendorUid);
  const vendorRef = db.collection("vendors").doc(vendorUid);

  const [userDoc, vendorDoc] = await Promise.all([
    userRef.get(),
    vendorRef.get(),
  ]);

  if (!userDoc.exists) {
    throw new Error("Vendor user document not found.");
  }

  if (!vendorDoc.exists) {
    throw new Error("Vendor profile document not found.");
  }

  if (vendorDoc.get("userId") !== vendorUid) {
    throw new Error("Vendor userId does not match UID.");
  }

  await userRef.update({
    userType: "vendor",
  });

  console.log("SUCCESS: userType = vendor");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
