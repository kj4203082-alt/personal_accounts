/// Google Cloud settings for sign-in and Drive backup.
///
/// On Android, google_sign_in 7 uses Credential Manager, which requires the
/// client ID of a **Web application** OAuth client (not the Android one).
/// Create it in Google Cloud Console > APIs & Services > Credentials, in the
/// same project as the Android OAuth client (package
/// com.etihadamu.personal_accounts + SHA-1 of the signing key).
///
/// Example: '1234567890-abc123.apps.googleusercontent.com'
const String googleServerClientId =
    '922018628614-4lpnjj23r5r687biodjrl7ghmhvl5ok7.apps.googleusercontent.com';
