# Promotion

I built the image once. Then I deployed that same image to `integration`, and after it worked and I approved it, to `prod`.

## The image

| | |
|---|---|
| **digest** | `sha256:4304983e14b62baffc64f35e07d33d3e95b7ac0b9b611de5c56e62c21111075e` |
| **image** | `ghcr.io/marharytafilipovych/margosha-catshop-labs@sha256:4304983e14b62baffc64f35e07d33d3e95b7ac0b9b611de5c56e62c21111075e` |
| **where the digest is resolved** | [`lab-05.yml`](../.github/workflows/lab-05.yml), job `resolve`, step "Resolve the tag to a digest", the `docker buildx imagetools inspect` line |
| **the run** | https://github.com/MarharytaFilipovych/margosha-catshop-labs/actions/runs/49542423837 (commit `a82c700`, branch `lab-05`) |

This record is from exactly the run above (in the table).
Later runs on `lab-05` (the QA bonus) deployed a newer digest.

## Where it went

| environment | URL | `/ready` config hash |
|---|---|---|
| integration | https://grizik.tech/MarharytaFilipovych/integration/ | `6bd72bee7b1769f3` |
| prod | https://grizik.tech/MarharytaFilipovych/prod/ | `f2d8d07ce05f8749` |

## Checks I did

```
curl -s https://grizik.tech/MarharytaFilipovych/integration/version
curl -s https://grizik.tech/MarharytaFilipovych/prod/version
```

Both showed the same `digest`, so both run the same image.

The `/ready` hashes are different, because each environment has its own `DB_PASSWORD`, `APP_SECRET` and `CAT_GREETING`.
