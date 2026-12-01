#!/usr/bin/env python3
"""Regenerate deals.json from Digikala's public "incredible offers" (پیشنهاد شگفت‌انگیز) API.

Usage:  python3 scripts/update_deals.py [--pages 4] [--limit 40] [--out deals.json]

- Prices in the API are in Rial; deals.json stores Toman (Rial / 10), like the app.
- Each deal gets its exact product page URL and that product's own image URL.
- Digikala's CDN answers the first request with a 307 + cookie; we keep a cookie jar and retry.
Re-run daily (e.g. from cron or a scheduled GitHub Action) and commit deals.json.
"""
import argparse, datetime as dt, http.cookiejar, json, sys, time, urllib.request

API = "https://api.digikala.com/v1/promotion-search/?promotion_types%5B%5D=incredible_offer&page={page}"
UA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148"

CATEGORY_RULES = [  # (substring in Digikala category path, app category key)
    ("زیورآلات", "gold"), ("سکه", "gold"), ("طلا و", "gold"), (" طلا", "gold"),
    ("موبایل", "digital"), ("کالای دیجیتال", "digital"), ("لپ تاپ", "digital"), ("کامپیوتر", "digital"),
    ("لوازم جانبی", "digital"), ("صوتی", "digital"), ("ساعت هوشمند", "digital"), ("کنسول", "digital"),
    ("خانگی", "homeAppliance"), ("آشپزخانه", "homeAppliance"), ("خانه", "homeAppliance"), ("ابزار", "homeAppliance"),
    ("مد و پوشاک", "fashion"), ("پوشاک", "fashion"), ("کفش", "fashion"), ("کیف", "fashion"), ("ساعت", "fashion"),
    ("سوپرمارکت", "supermarket"), ("خوراکی", "supermarket"), ("نوشیدنی", "supermarket"), ("کالاهای اساسی", "supermarket"),
    ("آرایشی", "beauty"), ("بهداشتی", "beauty"), ("زیبایی", "beauty"), ("سلامت", "beauty"),
]


def make_opener():
    jar = http.cookiejar.CookieJar()
    return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))


def get_json(opener, url, tries=4):
    last = None
    for i in range(tries):
        req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
        try:
            with opener.open(req, timeout=30) as r:
                body = r.read()
            return json.loads(body)
        except Exception as e:  # first hit is a 307 cookie challenge; the jar now holds the cookie
            last = e
            time.sleep(1 + i)
    raise RuntimeError(f"failed {url}: {last}")


def category_for(p):
    dl = p.get("data_layer") or {}
    path = " ".join(str(dl.get(k, "")) for k in ("category", "item_category2", "item_category3", "item_category4"))
    for needle, key in CATEGORY_RULES:
        if needle in path:
            return key
    return "general"


def to_deal(p, now):
    v = p.get("default_variant") or {}
    price = v.get("price") or {}
    sell, rrp = price.get("selling_price"), price.get("rrp_price")
    if not sell or not rrp or sell >= rrp or p.get("status") != "marketable":
        return None
    imgs = ((p.get("images") or {}).get("main") or {}).get("url") or []
    if not imgs:
        return None
    img = imgs[0].split("?")[0] + "?x-oss-process=image/resize,m_lfit,h_600,w_600/quality,q_85"
    expiry = price.get("time")  # "YYYY-MM-DD HH:MM:SS" Tehran time
    expiry_iso, days = None, 1
    if expiry:
        try:
            t = dt.datetime.strptime(expiry, "%Y-%m-%d %H:%M:%S").replace(tzinfo=dt.timezone(dt.timedelta(hours=3, minutes=30)))
            expiry_iso = "%04d-%02d-%02dT%02d:%02d:%02d+03:30" % (t.year, t.month, t.day, t.hour, t.minute, t.second)
            days = max(0, (t.date() - now.date()).days)
        except ValueError:
            pass
    return {
        "id": f"dk-{p['id']}",
        "title": (p.get("title_fa") or p.get("title_en") or "").strip(),
        "storeId": "digikala",
        "category": category_for(p),
        "oldPrice": int(rrp) // 10,          # Rial -> Toman
        "newPrice": int(sell) // 10,
        "code": None,
        "expiryDays": days,
        "expiry": expiry_iso,
        "url": f"https://www.digikala.com/product/dkp-{p['id']}/",
        "imageURL": img,
        "isFeatured": False,
        "discountPercent": int(price.get("discount_percent") or round((rrp - sell) * 100 / rrp)),
        "source": "digikala-api",
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pages", type=int, default=4)
    ap.add_argument("--limit", type=int, default=40)
    ap.add_argument("--out", default="deals.json")
    a = ap.parse_args()
    opener = make_opener()
    now = dt.datetime.now(dt.timezone(dt.timedelta(hours=3, minutes=30)))
    seen, deals = set(), []
    for page in range(1, a.pages + 1):
        data = get_json(opener, API.format(page=page))
        for p in (data.get("data") or {}).get("products") or []:
            d = to_deal(p, now)
            if d and d["id"] not in seen:
                seen.add(d["id"]); deals.append(d)
    if not deals:
        sys.exit("no deals fetched; deals.json left unchanged")
    # Keep a varied set: best discounts first, but cap any one category at 40% of the list.
    deals.sort(key=lambda d: d["discountPercent"], reverse=True)
    cap, counts, picked = max(4, int(a.limit * 0.4)), {}, []
    for d in deals:
        if counts.get(d["category"], 0) < cap:
            picked.append(d); counts[d["category"]] = counts.get(d["category"], 0) + 1
        if len(picked) >= a.limit:
            break
    for d in picked[:6]:
        d["isFeatured"] = True
    out = {"updatedAt": "%04d-%02d-%02dT%02d:%02d:%02d+03:30" % (now.year, now.month, now.day, now.hour, now.minute, now.second), "source": "Digikala incredible offers API", "currency": "toman", "deals": picked}
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    print(f"wrote {len(picked)} deals to {a.out}; categories: {counts}")


if __name__ == "__main__":
    main()
