# Live Jury email templates

Paste each file into Supabase Dashboard → Authentication → Emails → Templates.

| Template | File | Subject |
| --- | --- | --- |
| Confirm signup | confirmation.html | Your Live Jury confirmation code |
| Reset password | recovery.html | Your Live Jury password reset code |
| Change email address | email_change.html | Confirm your new Live Jury email: your code |
| Magic link | magic_link.html | Your Live Jury sign-in code |
| Invite user | invite.html | You're invited to Live Jury |
| Reauthentication | reauthentication.html | Your Live Jury confirmation code |

Every template sends a code (`{{ .Token }}`) rather than a link, so nothing depends on
redirect URLs and the code works on any device. The app has a code-entry step
for sign-up confirmation and password reset.
