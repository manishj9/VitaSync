# VitaSync Gemini proxy (Firebase Cloud Functions)

This replaces the old design where the iOS app held the real Gemini API key
and called `generativelanguage.googleapis.com` directly — anyone who
downloaded the app could unzip the IPA, read the key out of it, and use it
against your Google Cloud billing with no rate limit.

Now the app calls **this function** with a lightweight app-identifying
token, and only this function (running on your Firebase project) holds the
real Gemini key, stored as a Firebase secret — never in the app bundle,
never in git.

## One-time setup

```bash
npm install -g firebase-tools   # if you don't have it already
firebase login
cd firebase
firebase use --add              # pick or create your Firebase project
```

## Set the secrets

```bash
# Your real Gemini key from aistudio.google.com — stored encrypted by
# Firebase, never shipped to the client.
firebase functions:secrets:set GEMINI_API_KEY

# A random token the APP (not Google) uses to authenticate to this
# function. Generate one and keep it — you'll also put it in the app's
# Secrets.plist.
openssl rand -hex 32
firebase functions:secrets:set APP_PROXY_TOKEN
```

## Deploy

```bash
firebase deploy --only functions
```

The CLI prints the function's HTTPS URL on success, e.g.:

```
https://us-central1-<your-project-id>.cloudfunctions.net/generateInsight
```

## Point the app at it

In the iOS project's (gitignored) `Secrets.plist`, set:

```xml
<key>PROXY_BASE_URL</key>
<string>https://us-central1-<your-project-id>.cloudfunctions.net</string>
<key>PROXY_APP_TOKEN</key>
<string><the same token you set as APP_PROXY_TOKEN above></string>
```

See `VitaSyncApp/Resources/Secrets.plist.template` for the full file shape.

## Rotating the token or key

Both secrets can be rotated without an App Store release for the Gemini
key (it never left your server). The app token does ship in the binary,
so rotating it requires shipping a new build with the new value in
`Secrets.plist` — but even if it leaks, it only grants calls to this one
endpoint, not direct access to your Gemini key or billing.

```bash
firebase functions:secrets:set GEMINI_API_KEY   # new value, then redeploy
firebase functions:secrets:set APP_PROXY_TOKEN  # new value, then redeploy
firebase deploy --only functions
```

## Further hardening (optional, not done here)

`APP_PROXY_TOKEN` stops casual key extraction but a determined
reverse-engineer can still pull it out of the compiled binary and call
this function directly (they just can't get the real Gemini key or hit
Google's API with your billing). To close that gap too, add
[Firebase App Check](https://firebase.google.com/docs/app-check) with the
App Attest provider on iOS and set `enforceAppCheck: true` on this
function — that verifies each request actually comes from a genuine,
unmodified instance of your app, not just something holding a copied
token. This needs adding the Firebase iOS SDK to the Xcode project, which
wasn't done here to avoid changing project dependencies without being
asked.
