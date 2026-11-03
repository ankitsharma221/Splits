# 👑 SplitSnap — Auto-Detect UPI Payments & Split Instantly

<p align="center">
  <b>A privacy-first, offline-first Flutter application that automatically detects Indian UPI payments and splits expenses with friends without manual typing.</b>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.32+-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.4+-0175C2?logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/Database-SQLite-003B57?logo=sqlite&logoColor=white" alt="SQLite" />
  <img src="https://img.shields.io/badge/Platform-Android%20%7C%20Web-4CAF50" alt="Platform" />
  <img src="https://img.shields.io/badge/License-MIT-F59E0B" alt="License" />
</p>

---

## 🌟 Key Features

### ⚡ 1. Automatic UPI SMS Detection
- Background service continuously monitors incoming bank debit notifications on Android.
- Custom regex parser extracts the **amount**, **merchant / payee name**, **bank**, and **UPI Reference ID** across major Indian banks (*SBI, HDFC, ICICI, Axis, Kotak, PNB, BOB, IndusInd, Paytm, PhonePe, Google Pay, CRED, etc.*).
- Incoming credits and OTP messages are automatically ignored.

### 🟢 2. Royal Floating Overlay Bubble
- When a payment is detected, a sleek emerald and gold floating bubble appears over the screen.
- **Tap Bubble**: Opens the quick-action split sheet immediately.
- **Ignore Bubble**: If untouched for 3 minutes, it automatically archives the transaction as an *incomplete draft* and posts a silent notification.

### 📍 3. Passive Venue & Context Capture
- Silently records GPS location (with reverse geocoded locality names) and connected Wi-Fi SSID in the background so you always remember where an expense occurred.

### 👥 4. Equal & Custom Expense Splitting
- **Equal Split**: Instant automatic division among all participants.
- **Custom Split**: Set custom amounts per friend with **real-time balance indicators** (detects under-allocation or over-allocation).
- Import friends directly from device contacts or type custom names.
- Attach receipt and bill photos from camera or gallery.

### 📲 5. 1-Tap WhatsApp Payment Reminders
- Send personalized, pre-filled settlement requests directly to friends on WhatsApp (e.g. *"Hi Rahul, you owe ₹450 for Swiggy..."*).

### 🔒 6. 100% Private & Offline
- All transactions, contacts, notes, and photos reside solely in your local **SQLite** database (`splitsnap.db`).
- Zero cloud syncing, zero accounts, and zero analytics tracking.

### 🧪 7. Built-in UPI Payment Simulator
- Test the complete payment detection and splitting flow without needing live bank SMS. Available directly inside **Settings & Privacy ➔ Simulate UPI Payment**.

---

## 📱 Screenshots & UI Highlights

| Royal Dashboard | Split Breakdown | Expense Editor | Developer Simulator |
| :---: | :---: | :---: | :---: |
| Outstanding debt cards & transaction filters | Context tags, receipts & WhatsApp reminders | Equal/Custom allocation with balance checks | 1-click payment simulation in Settings |

---

## 🛠️ Tech Stack & Architecture

- **Framework**: [Flutter](https://flutter.dev) (Material 3)
- **Language**: [Dart](https://dart.dev) (SDK `>=3.4.0 <4.0.0`)
- **State Management**: [Flutter Riverpod](https://pub.dev/packages/flutter_riverpod) (`AsyncNotifierProvider`, `FutureProvider.family`)
- **Local Storage**: [sqflite](https://pub.dev/packages/sqflite) & [sqflite_common_ffi_web](https://pub.dev/packages/sqflite_common_ffi_web)
- **Background Tasks**: [flutter_background_service](https://pub.dev/packages/flutter_background_service)
- **Overlay Window**: [flutter_overlay_window](https://pub.dev/packages/flutter_overlay_window)
- **Context Services**: [geolocator](https://pub.dev/packages/geolocator), [geocoding](https://pub.dev/packages/geocoding), [network_info_plus](https://pub.dev/packages/network_info_plus)
- **Contacts & Media**: [flutter_contacts](https://pub.dev/packages/flutter_contacts), [image_picker](https://pub.dev/packages/image_picker)

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.27.0 or higher)
- Android Studio / VS Code with Flutter extension
- Java 17+ (for Android builds)

### Installation
```bash
# Clone repository
git clone https://github.com/ankitsharma221/split-snap.git
cd split-snap

# Install dependencies
flutter pub get
```

### Running on Mobile (Android)
```bash
flutter run
```

### Running on Web
```bash
flutter run -d chrome
```
*Or build for web production:*
```bash
flutter build web
```

### Running Tests
```bash
# Run complete test suite (UPI Parser, Models, Widgets)
flutter test

# Run analyzer
flutter analyze lib test
```

---

## 📂 Project Structure

```
split_snap/
├── lib/
│   ├── core/
│   │   ├── database/       # SQLite database initialization & migrations
│   │   ├── services/       # Background SMS, overlay bubble, context capture & notifications
│   │   └── utils/          # Indian bank UPI SMS regex parser
│   ├── models/             # Data models (Split, SplitMember, DetectedPayment)
│   ├── providers/          # Riverpod state providers
│   ├── screens/
│   │   ├── add_edit_split/ # Manual split creation and editing
│   │   ├── home/           # Main dashboard with stats & transaction filters
│   │   ├── onboarding/     # Royal introduction and permission setup
│   │   ├── settings/       # Settings, privacy info & payment simulator
│   │   ├── split_detail/   # Detailed view with settlement & WhatsApp reminders
│   │   └── split_popup/    # Floating bubble quick-save bottom sheet
│   ├── widgets/            # Reusable UI cards & components
│   └── main.dart           # App entry point & multi-isolate registration
├── test/
│   ├── models_test.dart    # Model serialization & calculation tests
│   ├── upi_parser_test.dart# Bank SMS parsing test suite
│   └── widgets_test.dart   # UI widget rendering tests
└── pubspec.yaml            # Project dependencies & assets
```

---

## 🔒 Permissions & Security

| Permission | Reason |
| :--- | :--- |
| `READ_SMS` / `RECEIVE_SMS` | Detect incoming bank UPI debit SMS locally |
| `SYSTEM_ALERT_WINDOW` | Display the private floating action bubble |
| `ACCESS_FINE_LOCATION` | Automatically capture venue location when you pay |
| `ACCESS_WIFI_STATE` | Store connected Wi-Fi network for contextual memory |
| `READ_CONTACTS` | Quick friend picker for splitting debts |
| `POST_NOTIFICATIONS` | Silent notification for auto-archived incomplete splits |

---

## 📄 License
This project is open source and available under the [MIT License](LICENSE).
