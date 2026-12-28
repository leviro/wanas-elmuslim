# Cards without the signature

Greeting cards carry the app's signature. Sending one without it is paid for
through Google Play (`lib/features/cards/signature_pass.dart`). There is no
server: what Play says the account owns is what counts.

Create in Play Console, under Monetise:

| Product | Type | Id | Price |
| --- | --- | --- | --- |
| One card | One-time product (consumed after use) | `card_no_signature` | 5 EGP |
| Every card | Subscription, monthly base plan, no trial | `no_signature_monthly` | 30 EGP |

Play Console refuses a price under its minimum for a country and shows the
range. Purchases only work in a build installed from Play (a licence tester on
the internal track), never in the `.dev` copy or an APK from GitHub.
