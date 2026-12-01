# تخفیف‌یاب (DiscountApp)

SwiftUI iPhone app (Persian, RTL) that collects store discounts in one place.

## Live deals
- The app downloads `deals.json` from this repo (`https://raw.githubusercontent.com/mehrab3660-prog/Muses/main/deals.json`) on launch, on pull-to-refresh and on the refresh button.
- The last good download is cached on disk; if offline, the cache is shown, and if there is no cache, the built-in sample deals (marked «نمونه»).
- `deals.json` is generated from Digikala's public "incredible offers" API by `scripts/update_deals.py` (prices converted from Rial to Toman, exact product page + product image per deal):
  ```
  python3 scripts/update_deals.py --pages 6 --limit 40
  ```
- `.github/workflows/update-deals.yml` re-runs the script daily at 00:10 Tehran time and commits the new file.

## Other
- Font: Vazirmatn (SIL OFL, `DiscountApp/Fonts/`).
- Local notifications only: «تخفیف جدید رسید» when a refresh brings unseen deals, optional daily reminder at 20:00 (settings sheet).
- Affiliate links: set `AppConfig.affiliateTag` in `Models.swift` (empty by default) to append a query string to every store link.
- Build: `.github/workflows/ios-build.yml` produces an unsigned IPA, published at release `ipa-latest`.
