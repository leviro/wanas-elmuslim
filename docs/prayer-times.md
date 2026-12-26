# How prayer times are calculated

Everything runs on the phone, with [`adhan_dart`](https://pub.dev/packages/adhan_dart)
(MIT). Its astronomy follows Jean Meeus, *Astronomical Algorithms*.

## Inputs

| Input | From |
| --- | --- |
| Date | The phone's calendar day |
| Latitude φ, longitude λ | A chosen city, or GPS (approximate location) |
| Method | A Fajr angle, an Isha angle or interval, and small fixed offsets |
| Madhab | Shafi or Hanafi, for Asr only |

## Steps

1. **Sun position.** The date becomes a Julian day. From it come the sun's
   declination δ (how far north or south it is) and right ascension, using the
   day before and after for interpolation.
2. **Solar noon.** The moment the sun is highest at longitude λ.
   Dhuhr is solar noon plus the method's offset (1 minute for the Egyptian
   method).
3. **Hour angle.** For a sun altitude h, the time from solar noon is H / 15
   hours, where

   ```
   cos H = (sin h − sin φ · sin δ) / (cos φ · cos δ)
   ```

4. Each time is one altitude:

   | Time | Altitude h | Side of noon |
   | --- | --- | --- |
   | Fajr | −(Fajr angle) | before |
   | Sunrise | −0.833° | before |
   | Asr | atan(1 / (n + tan\|φ − δ\|)) | after |
   | Maghrib (sunset) | −0.833° | after |
   | Isha | −(Isha angle), or Maghrib + interval | after |

   −0.833° is the sun's radius (16′) plus atmospheric refraction (34′).
   For Asr, n is the shadow length in object heights beyond the noon shadow:
   1 for Shafi, 2 for Hanafi.
5. **High latitudes.** Fajr is never earlier, and Isha never later, than half
   the night away from sunrise or sunset.
6. **Rounding** to the nearest minute, then conversion to the phone's time zone.

## Methods

| Method | Fajr | Isha | Fixed offsets (minutes) |
| --- | --- | --- | --- |
| Egyptian | 19.5° | 17.5° | Dhuhr +1 |
| Umm al-Qura | 18.5° | Maghrib + 90 (120 in Ramadan) | |
| Muslim World League | 18° | 17° | Dhuhr +1 |
| Karachi | 18° | 18° | Dhuhr +1 |
| Dubai | 18.2° | 18.2° | Sunrise −3, Dhuhr +3, Asr +3, Maghrib +3 |
| Kuwait | 18° | 17.5° | |
| Qatar | 18° | Maghrib + 90 | |
| Jordan | 18° | 18° | Maghrib +5 |
| Turkiye | 18° | 17° | Sunrise −7, Dhuhr +5, Asr +4, Maghrib +7 |
| North America (ISNA) | 15° | 15° | Dhuhr +1 |
| Algeria | 18° | 17° | |
| Tunisia | 18° | 18° | |
| Morocco | 19° | 17° | Sunrise −3, Dhuhr +5, Maghrib +5 |

The Ramadan change for Umm al-Qura is added by this app.

## Worked example: Cairo, 26 December 2026, Egyptian method

φ = 30.04°, δ = −23.36°, solar noon 11:55.7.

| Time | h | H | Result |
| --- | --- | --- | --- |
| Fajr | −19.5° | 6 h 39 m | 5:16 |
| Sunrise | −0.833° | 5 h 06 m | 6:49 |
| Dhuhr | noon + 1 | | 11:57 |
| Asr (Shafi) | 23.08° | 2 h 48 m | 14:44 |
| Maghrib | −0.833° | 5 h 06 m | 17:02 |
| Isha | −17.5° | 6 h 30 m | 18:25 |

## Accuracy and limits

- Tests compare Cairo (summer and winter), Makkah and London with the Aladhan
  API. All values are within 2 minutes.
- Elevation above sea level and unusual refraction are not modelled.
- Official timetables may add their own precaution minutes.
- Times are shown in the phone's time zone, so a city in another zone is shown
  converted.
