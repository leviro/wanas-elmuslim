# Nearby mosques (Google Places)

The list uses Places API (New), Nearby Search. It is billed by Google after
5,000 searches a month (Pro SKU, checked 2026-12-28).

1. In Google Cloud: create a project, turn on billing and enable
   "Places API (New)".
2. Create an API key. Restrict it to Android apps and add the package names and
   SHA-1 certificates that will use it (`com.wanas.elmuslim` with the Play
   signing certificate, and `com.wanas.elmuslim.dev` with the debug one).
   Restrict it to the Places API.
3. Cap the daily requests: Google Maps Platform, Quotas, Places API (New),
   SearchNearby per day, 150. The key ships inside the app and can be read from
   it, and the Android restriction only checks headers anyone can copy, so this
   cap is what bounds the bill. Past it the app offers the maps app instead.
4. Put it in `android/private.properties`, which git ignores:

   ```
   mapsKey=AIza...
   ```

   The Play release workflow reads `MAPS_API_KEY` from the environment instead.

Without a key the mosque button opens the phone's maps app, as before. Update
the Play Data safety form: precise location is sent to Google for this feature.
