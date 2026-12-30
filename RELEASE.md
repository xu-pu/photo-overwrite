# Releasing Photo Overwrite on the App Store

The app, icon, screenshots and listing text are ready. What's left needs your Apple account: a paid membership, the App Store Connect record, the upload and the submission. Expect about an hour of clicking, then 1–3 days for Apple's review.

Everything you'll paste or upload is in `AppStore/`:

| What | File |
| --- | --- |
| Name, subtitle, description, keywords, review notes | `AppStore/listing.md` |
| Screenshots: 4 for iPhone, 3 for iPad | `AppStore/screenshots/iphone-*.png`, `ipad-*.png` |
| Privacy policy text | `AppStore/privacy.md` |
| Icon (Xcode uploads it with the build) | `AppStore/icon-1024.png` |

## 1. Join the Apple Developer Program (once)

1. Go to <https://developer.apple.com/programs/enroll/> and enrol as an **individual**. It costs 99 USD a year (or the local price), and your Apple Account needs two-factor authentication.
2. Wait for the confirmation email. This usually takes a few hours, sometimes up to two days.
3. In Xcode, open **Settings › Accounts** and select your Apple Account. A team with your name should now appear next to "Personal Team".

## 2. Switch the project to the paid team

1. Find your **Team ID**: <https://developer.apple.com/account> › Membership details (10 characters, e.g. `AB12CD34EF`).
2. In `project.yml`, replace `DEVELOPMENT_TEAM: 9784L2PMW3` with your new Team ID.
3. Regenerate the project in Terminal:

   ```bash
   cd ~/Code/Personal/photos-versions && xcodegen generate
   ```

4. Open `PhotoOverwrite.xcodeproj` in Xcode. Under **Signing & Capabilities**, both targets (PhotoOverwrite and OverwriteExtension) should show your team with no red errors.

> If Xcode says the bundle ID `de.puxu.photooverwrite` is not available, the free team may still hold it. Delete the app from your iPhone and iPad and try again a day later, or ask me to switch to a new ID (a two-line change).

## 3. Host the privacy policy and a support page

Apple requires two web addresses. The simplest free option is one public GitHub Gist:

1. Go to <https://gist.github.com>, paste the contents of `AppStore/privacy.md`, name the file `privacy.md`, and click **Create public gist**. Copy its URL.
2. Use that same URL as the **Support URL**, or create a second gist with a single line such as "Questions about Photo Overwrite: open an issue or email <your address>".

## 4. Create the app in App Store Connect

1. Open <https://appstoreconnect.apple.com> › **Apps** › **+** › **New App**.
2. Fill in:
   - Platforms: **iOS**
   - Name: **Photo Overwrite**. If it's taken, use "Photo Overwrite – Replace Edit".
   - Primary language: **English (U.S.)**
   - Bundle ID: **de.puxu.photooverwrite** (it appears in the list after step 2)
   - SKU: **photooverwrite1** (any text you like; customers never see it)
   - User access: **Full Access**
3. Click **Create**.

## 5. Upload the build from Xcode

1. In Xcode, set the run destination at the top to **Any iOS Device (arm64)**.
2. Choose **Product › Archive** and wait for the Organizer window to open.
3. Select the new archive and click **Distribute App** › **App Store Connect** › **Distribute**. Keep the default options.
4. Wait for the email "has completed processing", usually 10–30 minutes. There is no encryption question: the app already declares it uses none.

## 6. Fill in the store page

In App Store Connect, open the app. Copy each value from `AppStore/listing.md`.

1. **App Information** (left sidebar): Subtitle, Category (Photo & Video, then Utilities), Content Rights: "No third-party content".
2. **Pricing and Availability**: Price **Free**, all countries.
3. **App Privacy**: Privacy Policy URL (the gist from step 3). Click **Get Started**, answer **"No, we do not collect data"** and **Publish**.
4. **Age Rating** (App Information): answer every question **No / None**. The result is 4+.
5. Open the version page **iOS App › 1.0 Prepare for Submission**:
   - **iPhone 6.9" Display**: drag in `iphone-1.png` to `iphone-4.png`, in that order.
   - **iPad 13" Display**: drag in `ipad-1.png` to `ipad-3.png`.
   - Promotional Text, Description, Keywords, Support URL: paste from `listing.md`.
   - **Build**: click **+** and choose the build you uploaded.
   - Copyright: `2026 Pu Xu`.
   - **App Review Information**: untick "Sign-in required", add your phone and email, and paste the review notes from `listing.md`. The notes tell the reviewer where to find the extension, since the app itself only shows instructions.
   - Version Release: **Automatically release this version** (or Manually, if you want to choose the day).
6. Click **Save**.

## 7. Submit

1. Click **Add for Review**, then **Submit for Review**.
2. Status moves through *Waiting for Review* and *In Review* to *Ready for Distribution*, usually within 1–3 days. You get an email at each step.
3. If the reviewer has a question, it arrives in **App Review** messages in App Store Connect. Reply there; you don't need to upload a new build just to answer.

## If the review is rejected

| Likely reason | What to do |
| --- | --- |
| 4.2 Minimum functionality: "the app only shows instructions" | Reply that it is a Photos editing extension. Its features run inside Photos, and the review notes give the exact steps. Extensions like this are allowed. |
| 2.1 Can't find the feature | Reply with the four steps from the review notes, or attach a short screen recording from your iPhone. |
| Privacy policy link broken | Make sure the gist is public, then resubmit. |

## Later updates

1. Bump the version in `project.yml` (`MARKETING_VERSION: "1.1"`, `CURRENT_PROJECT_VERSION: "2"`) and run `xcodegen generate`.
2. Archive and upload as in step 5.
3. In App Store Connect, click **+** next to *iOS App* to add the new version, fill in **What's New**, pick the new build, and submit.

To test with friends before release, open the **TestFlight** tab after an upload and add testers by email. No review is needed for up to 100 internal testers.
