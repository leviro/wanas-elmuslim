# Adhkar counts that disagree with their text

The owner asked on 2026-12-28 for the counter to match the text. The fixes are in
`content/edits/adhkar.json`: `rn0x:1:9`, `33:1`, `37:2`, `42:1`, `49:2` have new
counts, and `2:8`, `27:1`, `27:2`, `27:4`, `124:1` are said piece by piece.

These still count once, because the number belongs to a narration or to one part
of a longer text:

| Category | Id | Text mentions |
| --- | --- | --- |
| دعاء الاستفتاح | `rn0x:18:5` | 3 |
| ما يفعل من رأى الرؤيا أو الحلم | `rn0x:31:1` | 3 |
| ما يقال في المجلس | `rn0x:84:1` | 100 |
| دعاء الوقوف على الصفا والمروة | `rn0x:118:1` | 3 |
| الاستغفار و التوبة | `rn0x:129:2` | 100 |
| الاستغفار و التوبة | `rn0x:129:6` | 100 |
