# PitchHammer — Cricket Credit Auction App

**PitchHammer** is a Flutter Android mobile app for running fair cricket player auctions using **credit points** instead of real money.

## Key Features
- **Configurable Auction Rooms:** Choose team count (`2–16`), starting credit points per team, squad size (default **15**), custom team names/codes/colors, and default base price.
- **Per-Player Base Prices:** Set an individual base price for every player manually or via CSV/Excel import.
- **15-Member Squad Role Limits (Configurable):** Balanced defaults (`BAT 4–6`, `WK 1–3`, `AR 2–4`, `BOWL 4–6`), editable per room with live feasibility validation.
- **Tiered Bid Increment Slabs (Configurable):** Default `0–199 (+10)`, `200–499 (+25)`, `500–999 (+50)`, `1000+ (+100)`.
- **Smart Fairness Lock (Max-Bid Engine):**
  - Blocks any bid that would leave a team unable to afford its remaining squad slots at the minimum remaining base prices.
  - Blocks bids that exceed role maximums or make required role minimums mathematically unreachable.
- **Manual Hammer Control (No Anti-Sniping Timer):** Auctioneer controls **SOLD**, **UNSOLD**, **Undo Last Bid**, **Undo Last Sale**, **Re-auction Unsold Round**, and **Reset**.
- **Excel (`.xlsx`) & CSV Export + Player Import:**
  - Export final squads to a multi-sheet Excel workbook (`Summary`, `All Squads`, per-team sheets, `Unsold & Pending`) or CSV and share directly from your phone.
  - Import player pools from `.csv` or `.xlsx` (with a built-in shareable template).
- **Online Real-Time Sync (Plug-and-Play Firebase) + Instant Local Test Mode:**
  - Runs immediately in **Local Test Mode** with Host/Owner view switching so you can test multi-team bidding right away on a single phone.
  - Drop in your own `android/app/google-services.json` from Firebase to automatically enable multi-phone real-time Cloud Firestore rooms (with atomic transactions!).

## Enable Online Real-Time Multi-Phone Bidding (Firebase)
1. Create a free Firebase project at https://console.firebase.google.com/
2. Enable **Authentication → Anonymous** and **Firestore Database**.
3. Register Android app package `com.pitchhammer.pitchhammer`, download `google-services.json`, and place it at `android/app/google-services.json`.
4. Commit & push — GitHub Actions detects `google-services.json` automatically and builds the online-enabled APK!

See the in-app **Online Real-Time Setup** screen for copyable Firestore security rules.

## Automated APK Builds via GitHub Actions
Every push to `main` (or manual run via **Actions → Build Android APK → Run workflow**) compiles `app-release.apk`, uploads it as an Actions artifact, and attaches `PitchHammer-android.apk` to the **latest** GitHub Release.
