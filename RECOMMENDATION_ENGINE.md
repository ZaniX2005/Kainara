# Motif color recommendation

`GET /api/motifs/recommend` implements deterministic matching against the
published `motifs.warna_dominan` string-array metadata. Repeated `color` query
parameters are normalized by trimming whitespace and case-folding. Results
include exact `matched_colors` and `match_count`, sorted by match count descending
and motif name ascending. Invalid/empty palettes are rejected. The route does
not analyze skin tone, infer undertones, use an ML model, personalize from user
history, or recommend outfits. A motif without a valid color array is omitted.

Backend unit tests cover empty-palette rejection, published-row filtering, and
ranking. The Flutter API client sends repeated parameters and parses evidence;
check `PROGRESS.md` for live integration test status.
