# SplitSnap

**Remember your day, then split it in one go.**

You pay ₹40 here and ₹120 there. A month later you can't remember which shop it was or what you bought. SplitSnap keeps every small UPI payment with a photo, a time and a place, and shows each day as a story. When it's time to settle up, you split the whole day at once.

## How it works

1. **Pay.** Two ways, both in your own UPI app (GPay, PhonePe, Paytm or any other):
   - *Every shop.* Tap **Open PhonePe**, scan and pay there as you always do, then come back and type the amount. One scan.
   - *Registered shops.* Tap **Big shop? Scan here** and pay straight from SplitSnap's own scanner, which also keeps the shop's name and a photo of the counter. UPI apps block payments that another app starts to a personal QR, so those would need a second scan.
2. **Snap.** Take a photo of what you bought, tap a tag like Food or Ride, or skip.
3. **My day.** Every payment of the day in order, with photos, times and the place. Swipe between days, or search "Aman momos".
4. **One line at night.** A quiet reminder asks for one line about the day. Type it or say it.
5. **Split.** Untick what was only yours, choose how many people, and send one card with a UPI QR to the group.
6. **Friends.** Who owes you, added up across every split.

Nothing pops up while you pay, and the app never sends anything by itself.

## Private by design

Everything stays on the phone. There is no login and no server. See [docs/PRIVACY.md](docs/PRIVACY.md).

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.32.8 or newer and Java 17 or newer.

```bash
flutter pub get
flutter run
```

Check your changes:

```bash
flutter analyze lib test
flutter test
```

Build an APK to install on a phone:

```bash
flutter build apk --release --flavor standard --target-platform android-arm,android-arm64
```

### Two versions

| Version | What's different |
| :--- | :--- |
| `standard` | For the Play Store. |
| `sms` | Can also read bank SMS to add payments you forgot to scan. Off until you turn it on in Settings. The Play Store restricts SMS access, so this one is only for installing yourself. |

## Permissions

| Permission | Why |
| :--- | :--- |
| Camera | Scan QRs and photograph what you bought |
| Location | Remember where you paid, only at that moment |
| Notifications | The night reminder |
| Microphone | Speaking your line for the day |
| Contacts | Picking friends to split with |
| SMS (`sms` version only) | Finding payments you forgot to scan |

## Publishing

[docs/PLAY_STORE.md](docs/PLAY_STORE.md) lists every step.

## License

MIT. The fonts in `assets/fonts/` have their own licences, included next to them.
