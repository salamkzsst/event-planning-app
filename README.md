# Meeaad (مِيعاد) – Intelligent Event Planning Platform

## Project Overview

Meeaad is a graduation project designed to simplify event planning by connecting customers with event service providers through a centralized mobile application.

## Main Features

- Customer and service provider accounts.
- Service browsing, searching, and filtering.
- Intelligent service recommendations.
- Booking management and status tracking.
- Direct messaging and notifications.
- Event budget management.
- Ratings and reviews.
- Demonstration payment functionality.

## Technologies

- Flutter and Dart
- Firebase Authentication
- Cloud Firestore
- Firebase Cloud Functions
- Firebase Storage
- Node.js
- Git and GitHub

## System Requirements

- Flutter SDK with Dart 3.13.4 or compatible version.
- Android Studio and Android Emulator.
- Node.js 24 and npm.
- Firebase CLI.
- Java runtime for Firebase emulators.

## Installation

Run the following commands from the project directory:

```bash
flutter pub get
cd functions
npm ci
cd ..
```

## Local Execution

Start the Firebase Emulator Suite:

```bash
firebase emulators:start --project event-planning-app-8d7e6 --only auth,firestore,storage,functions
```

Launch the application on an Android emulator:

```bash
flutter run --dart-define=USE_FIREBASE_EMULATORS=true
```

The separately stored database export can be restored using the Firebase CLI `--import` option when starting the emulators.

## Testing Results

| Evaluation | Result |
|---|---|
| Static Code Analysis | No issues found |
| Automated Tests | 103/103 passed |
| Bulk Data Import | Successful |
| Database Cleanup | Successful |
| Database Export | Successful |

## Current Dataset

The local database contains 21 service providers and 41 service records following the removal of designated test data.

## Current Limitations

Cloud deployment, production payment integration, remaining service information, and service image uploads require further completion.

## Academic Purpose

This application was developed as a Software Engineering graduation project for academic and demonstration purposes.