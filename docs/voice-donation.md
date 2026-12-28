# Donated voices

The public page is `site/content/{ar,en}/voice.md`. It states what a donor
agrees to and what the project promises.

To accept a recording:

1. Check that the email holds the signed declaration, and that the recording
   starts with the donor reading it.
2. Keep the email, the declaration and the original file outside this
   repository, with the private recordings (`docs/releasing.md`).
3. Never commit a donated recording here. Builds seal it with
   `tools/audio/seal.py`, as the other private recordings.
4. Credit the donor in the app only if they ask.

To withdraw one: remove it from the private assets, release the next version
without it, and delete the files on request. Tell the donor that installed
copies keep it until updated.
