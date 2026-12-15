# Promotion

I built the image once. Then I deployed that same image to `integration`, and after it worked and I approved it, to `prod`.

## The image

| | |
|---|---|
| **digest** | `sha256:b2c87b1fec2dbe4e5af0d4903d78550a80f81ce0705693bf2406f63787f9f957` |
| **image** | `ghcr.io/marharytafilipovych/margosha-catshop-labs@sha256:b2c87b1fec2dbe4e5af0d4903d78550a80f81ce0705693bf2406f63787f9f957` |
| **where the digest is resolved** | [`lab-05.yml`](../.github/workflows/lab-05.yml), job `resolve`, step "Resolve the tag to a digest", the `docker buildx imagetools inspect` line |
| **the run** | https://github.com/MarharytaFilipovych/margosha-catshop-labs/actions/runs/49553620342 (commit `c60f8d5`, branch `lab-05`) |

This record is from exactly the run above (in the table). The QA suite passed against integration in this run before prod started.

## Where it went

| environment | URL | `/ready` config hash |
|---|---|---|
| integration | https://grizik.tech/MarharytaFilipovych/integration/ | `6bd72bee7b1769f3` |
| prod | https://grizik.tech/MarharytaFilipovych/prod/ | `f2d8d07ce05f8749` |

## Checks I did

```
curl.exe -s https://grizik.tech/MarharytaFilipovych/integration/version
curl.exe -s https://grizik.tech/MarharytaFilipovych/prod/version
```

Both showed the same `digest`, so both run the same image.

The `/ready` hashes are different, because each environment has its own `DB_PASSWORD`, `APP_SECRET` and `CAT_GREETING`.
