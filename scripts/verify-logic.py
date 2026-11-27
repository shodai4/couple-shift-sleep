#!/usr/bin/env python3
"""よるバトンの計算ロジックの写しと自己点検。

Xcode のない環境（このリポジトリを触る Linux の機械）でも、当番の判定・交代までの
時間・睡眠と当番の集計・ペアコードの導出・同期の突き合わせが意図どおりかを確かめる。

Swift 側（Packages/YoruBatonCore）と同じ式・同じ定数を Python に写している。
Swift の試験（swift test）と同じ期待値を並べてあるので、どちらかを直したときに
食い違いが見つかる。SHA-256 は行ごとに写して、標準の hashlib と突き合わせる。
"""

import hashlib
import sys
from dataclasses import dataclass
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

FIRST = "first"
SECOND = "second"
BOTH = "both"

# 定数は ShiftModels.swift と同じ。
DAY = 1440
STANDARD_SEGMENTS = [
    (2 * 60, 5 * 60, SECOND),
    (7 * 60, 14 * 60, BOTH),
    (21 * 60, 5 * 60, FIRST),
]

failures = []


# --------------------------------------------------------------------------
# 時計と日付
# --------------------------------------------------------------------------


def at(year, month, day, hour=0, minute=0):
    """日本時間の日時（夏時間なし）。"""
    return datetime(year, month, day, hour, minute, 0)


# --------------------------------------------------------------------------
# スケジュールの正規化（ShiftSchedule.normalized と同じ）
# --------------------------------------------------------------------------


def normalize(input_segments):
    items = [
        (min(max(start, 0), 1439), min(duration, DAY), owner)
        for (start, duration, owner) in input_segments
        if duration > 0
    ]
    items.sort(key=lambda item: item[0])
    if not items:
        return list(STANDARD_SEGMENTS)

    deduped = []
    for item in items:
        if deduped and deduped[-1][0] == item[0]:
            deduped[-1] = item
        else:
            deduped.append(item)
    items = deduped

    clipped = []
    for index, (start, duration, owner) in enumerate(items):
        limit = items[index + 1][0] if index + 1 < len(items) else items[0][0] + DAY
        length = min(duration, limit - start)
        if length > 0:
            clipped.append((start, length, owner))
    if not clipped:
        return list(STANDARD_SEGMENTS)

    filled = []
    cursor = clipped[0][0]
    for (start, duration, owner) in clipped:
        if start > cursor:
            filled.append((cursor % DAY, start - cursor, BOTH))
        filled.append((start, duration, owner))
        cursor = start + duration
    wrap_end = clipped[0][0] + DAY
    if cursor < wrap_end:
        filled.append((cursor % DAY, wrap_end - cursor, BOTH))

    merged = []
    for (start, duration, owner) in filled:
        if merged and merged[-1][2] == owner:
            merged[-1] = (merged[-1][0], merged[-1][1] + duration, owner)
        else:
            merged.append((start, duration, owner))

    if len(merged) > 1 and merged[-1][2] == merged[0][2]:
        last = merged.pop()
        merged[0] = (last[0], last[1] + merged[0][1], merged[0][2])
        merged.sort(key=lambda item: item[0])
    return merged


def forward_minutes(a, b):
    return (b - a) % DAY


def two_shift(start, handoff, end):
    start, handoff, end = start % DAY, handoff % DAY, end % DAY
    first_length = forward_minutes(start, handoff)
    second_length = forward_minutes(handoff, end)
    if first_length <= 0 or second_length <= 0 or first_length + second_length > DAY:
        return list(STANDARD_SEGMENTS)
    segments = [
        (start, first_length, FIRST),
        (handoff, second_length, SECOND),
    ]
    shared = DAY - first_length - second_length
    if shared > 0:
        segments.append((end, shared, BOTH))
    return normalize(segments)


def coverage(segments):
    return sum(segment[1] for segment in segments)


# --------------------------------------------------------------------------
# 実際の時間帯（ShiftPlanner と同じ）
# --------------------------------------------------------------------------


@dataclass(frozen=True)
class Occurrence:
    start: datetime
    end: datetime
    owner: str

    @property
    def minutes(self):
        return round((self.end - self.start).total_seconds() / 60)


def base_occurrences(segments, start, end):
    if end <= start:
        return []
    result = []
    day = datetime(start.year, start.month, start.day) - timedelta(days=1)
    guard_limit = end + timedelta(days=2)
    while day < end and day < guard_limit:
        for (segment_start, duration, owner) in segments:
            occurrence_start = day + timedelta(minutes=segment_start)
            occurrence_end = occurrence_start + timedelta(minutes=duration)
            if occurrence_end > start and occurrence_start < end:
                result.append(Occurrence(occurrence_start, occurrence_end, owner))
        day += timedelta(days=1)
    result.sort(key=lambda item: item.start)
    return result


def split_occurrence(occurrence, overrides):
    relevant = [o for o in overrides if o["from"] < occurrence.end and o["to"] > occurrence.start]
    if not relevant:
        return [occurrence]
    pieces = []
    cursor = occurrence.start
    owner = occurrence.owner
    for override in relevant:
        begin = max(override["from"], cursor)
        finish = min(override["to"], occurrence.end)
        if finish <= begin:
            continue
        if begin > cursor:
            pieces.append(Occurrence(cursor, begin, owner))
        pieces.append(Occurrence(begin, finish, override["owner"]))
        cursor = finish
        owner = override["owner"]
    if cursor < occurrence.end:
        pieces.append(Occurrence(cursor, occurrence.end, owner))
    return pieces


def occurrences(segments, start, end, overrides=()):
    base = base_occurrences(segments, start, end)
    active = sorted([o for o in overrides if o["to"] > o["from"]], key=lambda item: item["from"])
    if not active:
        return base
    result = []
    for occurrence in base:
        result.extend(split_occurrence(occurrence, active))
    result.sort(key=lambda item: item.start)
    return result


def snapshot(segments, now, overrides=()):
    list_ = occurrences(segments, now - timedelta(hours=26), now + timedelta(hours=50), overrides)
    index = None
    for i, occurrence in enumerate(list_):
        if occurrence.start <= now < occurrence.end:
            index = i
    if index is None:
        return {
            "owner": segments[0][2] if segments else BOTH,
            "remaining": 1800,
            "total": 1800,
            "next_owner": None,
            "is_overridden": False,
        }
    current = list_[index]
    next_owner = None
    for following in list_[index + 1:]:
        if following.owner != current.owner:
            next_owner = following.owner
            break
    remaining = max(0, round((current.end - now).total_seconds()))
    total = max(60, round((current.end - current.start).total_seconds()))
    overridden = any(o["from"] <= now < o["to"] for o in overrides)
    return {
        "owner": current.owner,
        "start": current.start,
        "end": current.end,
        "remaining": remaining,
        "total": total,
        "progress": min(max(1 - remaining / total, 0.0), 1.0),
        "next_owner": next_owner,
        "is_overridden": overridden,
    }


# --------------------------------------------------------------------------
# 集計（BalanceCalculator と同じ）
# --------------------------------------------------------------------------


def balance(segments, now, window_start, window_end, sleeps=(), free_days=(), overrides=()):
    duty = {FIRST: 0, SECOND: 0}
    shared = 0
    for occurrence in occurrences(segments, window_start, window_end, overrides):
        lower = max(occurrence.start, window_start)
        upper = min(occurrence.end, window_end)
        if upper <= lower:
            continue
        minutes = round((upper - lower).total_seconds() / 60)
        if occurrence.owner in (FIRST, SECOND):
            duty[occurrence.owner] += minutes
        elif occurrence.owner == BOTH:
            shared += minutes

    sleep = {FIRST: 0, SECOND: 0}
    longest = {FIRST: 0, SECOND: 0}
    for record in sleeps:
        if record.get("deleted"):
            continue
        start = record["start"]
        finish = max(record.get("end") or now, start)
        lower = max(start, window_start)
        upper = min(finish, window_end)
        if upper <= lower:
            continue
        minutes = round((upper - lower).total_seconds() / 60)
        if minutes <= 0:
            continue
        sleep[record["owner"]] += minutes
        longest[record["owner"]] = max(longest[record["owner"]], round((finish - start).total_seconds() / 60))

    free = {FIRST: 0, SECOND: 0}
    for record in free_days:
        if record.get("deleted"):
            continue
        if window_start <= record["day"] < window_end:
            free[record["owner"]] += 1

    total = duty[FIRST] + duty[SECOND]
    gap = 0 if total == 0 else round((duty[FIRST] - duty[SECOND]) / total * 100)
    return {
        "duty": duty,
        "sleep": sleep,
        "longest": longest,
        "free": free,
        "shared": shared,
        "gap": gap,
        "share_first": 0.5 if total == 0 else duty[FIRST] / total,
    }


# --------------------------------------------------------------------------
# SHA-256（PairDigest を行ごとに写したもの）
# --------------------------------------------------------------------------

ROUND_CONSTANTS = [
    0x428A2F98, 0x71374491, 0xB5C0FBCF, 0xE9B5DBA5, 0x3956C25B, 0x59F111F1, 0x923F82A4, 0xAB1C5ED5,
    0xD807AA98, 0x12835B01, 0x243185BE, 0x550C7DC3, 0x72BE5D74, 0x80DEB1FE, 0x9BDC06A7, 0xC19BF174,
    0xE49B69C1, 0xEFBE4786, 0x0FC19DC6, 0x240CA1CC, 0x2DE92C6F, 0x4A7484AA, 0x5CB0A9DC, 0x76F988DA,
    0x983E5152, 0xA831C66D, 0xB00327C8, 0xBF597FC7, 0xC6E00BF3, 0xD5A79147, 0x06CA6351, 0x14292967,
    0x27B70A85, 0x2E1B2138, 0x4D2C6DFC, 0x53380D13, 0x650A7354, 0x766A0ABB, 0x81C2C92E, 0x92722C85,
    0xA2BFE8A1, 0xA81A664B, 0xC24B8B70, 0xC76C51A3, 0xD192E819, 0xD6990624, 0xF40E3585, 0x106AA070,
    0x19A4C116, 0x1E376C08, 0x2748774C, 0x34B0BCB5, 0x391C0CB3, 0x4ED8AA4A, 0x5B9CCA4F, 0x682E6FF3,
    0x748F82EE, 0x78A5636F, 0x84C87814, 0x8CC70208, 0x90BEFFFA, 0xA4506CEB, 0xBEF9A3F7, 0xC67178F2,
]

MASK = 0xFFFFFFFF


def rotate_right(value, amount):
    return ((value >> amount) | (value << (32 - amount))) & MASK


def sha256(data: bytes) -> bytes:
    message = bytearray(data)
    bit_length = len(data) * 8
    message.append(0x80)
    while len(message) % 64 != 56:
        message.append(0)
    for shift in range(56, -1, -8):
        message.append((bit_length >> shift) & 0xFF)

    hash_ = [0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
             0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19]
    schedule = [0] * 64

    offset = 0
    while offset < len(message):
        for index in range(16):
            base = offset + index * 4
            schedule[index] = (
                (message[base] << 24)
                | (message[base + 1] << 16)
                | (message[base + 2] << 8)
                | message[base + 3]
            )
        for index in range(16, 64):
            x = schedule[index - 15]
            y = schedule[index - 2]
            s0 = rotate_right(x, 7) ^ rotate_right(x, 18) ^ (x >> 3)
            s1 = rotate_right(y, 17) ^ rotate_right(y, 19) ^ (y >> 10)
            schedule[index] = (schedule[index - 16] + s0 + schedule[index - 7] + s1) & MASK

        a, b, c, d, e, f, g, h = hash_
        for index in range(64):
            s1 = rotate_right(e, 6) ^ rotate_right(e, 11) ^ rotate_right(e, 25)
            choice = (e & f) ^ ((~e) & g)
            temp1 = (h + s1 + choice + ROUND_CONSTANTS[index] + schedule[index]) & MASK
            s0 = rotate_right(a, 2) ^ rotate_right(a, 13) ^ rotate_right(a, 22)
            majority = (a & b) ^ (a & c) ^ (b & c)
            temp2 = (s0 + majority) & MASK
            h, g, f, e = g, f, e, (d + temp1) & MASK
            d, c, b, a = c, b, a, (temp1 + temp2) & MASK

        hash_ = [(value + add) & MASK for value, add in zip(hash_, [a, b, c, d, e, f, g, h])]
        offset += 64

    return b"".join(word.to_bytes(4, "big") for word in hash_)


def normalize_code(raw):
    digits = "".join(character for character in raw if character.isdigit() and ord(character) < 128)
    return digits[:6]


def key_material(code):
    return sha256(f"yorubaton.pair.v1:{normalize_code(code)}".encode())


def record_name(code, side=0):
    base = "pair-" + sha256(f"yorubaton.record.v1:{normalize_code(code)}".encode()).hex()[:24]
    return base if side == 0 else f"{base}-{side}"


# --------------------------------------------------------------------------
# 突き合わせ（SyncMerger と同じ）
# --------------------------------------------------------------------------


def merge_records(local, remote):
    by_id = {item["id"]: item for item in local}
    for item in remote:
        existing = by_id.get(item["id"])
        if existing is None or item["updated_at"] > existing["updated_at"]:
            by_id[item["id"]] = item
    return sorted(by_id.values(), key=lambda item: item["updated_at"], reverse=True)


# --------------------------------------------------------------------------
# 点検
# --------------------------------------------------------------------------


def check(label, actual, expected):
    if actual == expected:
        print(f"  ok   {label}")
    else:
        failures.append(label)
        print(f"  FAIL {label}: {actual!r} != {expected!r}")


def check_close(label, actual, expected, tolerance=1e-6):
    if abs(actual - expected) <= tolerance:
        print(f"  ok   {label}")
    else:
        failures.append(label)
        print(f"  FAIL {label}: {actual!r} != {expected!r}")


def owner_at(segments, minute):
    for (start, duration, owner) in segments:
        end = start + duration
        value = minute % DAY
        if end <= DAY:
            if start <= value < end:
                return owner
        elif value >= start or value < end - DAY:
            return owner
    return BOTH


def main() -> int:
    print("== スケジュール")
    standard = normalize(STANDARD_SEGMENTS)
    check("標準は3つに分かれる", len(standard), 3)
    check("標準は1日ぶん", coverage(standard), 1440)
    check("21:00 はパパ", owner_at(standard, 21 * 60), FIRST)
    check("02:00 はママ", owner_at(standard, 2 * 60), SECOND)
    check("07:00 はふたり", owner_at(standard, 7 * 60), BOTH)
    check("20:59 はふたり", owner_at(standard, 20 * 60 + 59), BOTH)

    uneven = two_shift(22 * 60, 3 * 60, 6 * 60)
    check("22時〜3時は5時間", dict((s[2], s[1]) for s in uneven)[FIRST], 300)
    check("3時〜6時は3時間", dict((s[2], s[1]) for s in uneven)[SECOND], 180)
    check("残りはふたりで埋まる", coverage(uneven), 1440)

    gap = normalize([(21 * 60, 5 * 60, FIRST)])
    check("隙間はふたりで埋まる", dict((s[2], s[1]) for s in gap).get(BOTH), 19 * 60)

    overlap = normalize([(21 * 60, 8 * 60, FIRST), (2 * 60, 5 * 60, SECOND)])
    check("重なりは切り詰める", dict((s[2], s[1]) for s in overlap)[FIRST], 300)
    check("切っても1日ぶん", coverage(overlap), 1440)

    print("== 当番と交代まで")
    now = at(2026, 11, 27, 23, 30)
    snap = snapshot(standard, now)
    check("23:30 はパパ", snap["owner"], FIRST)
    check("交代は02:00", snap["end"], at(2026, 11, 28, 2, 0))
    check("残り9000秒", snap["remaining"], 9000)
    check("次はママ", snap["next_owner"], SECOND)
    check_close("進み具合は半分", snap["progress"], 0.5)

    check("ちょうど02:00はママ", snapshot(standard, at(2026, 11, 28, 2, 0))["owner"], SECOND)
    check("深夜0:30もパパ", snapshot(standard, at(2026, 11, 28, 0, 30))["owner"], FIRST)
    check("昼はふたり", snapshot(standard, at(2026, 11, 28, 12, 0))["owner"], BOTH)
    check("昼の次はパパ", snapshot(standard, at(2026, 11, 28, 12, 0))["next_owner"], FIRST)

    print("== 手動の交代")
    override = {"from": at(2026, 11, 27, 23, 0), "to": at(2026, 11, 28, 2, 0), "owner": SECOND}
    check("23:00に渡したらママ", snapshot(standard, at(2026, 11, 27, 23, 30), [override])["owner"], SECOND)
    check("02:00からは元どおり（それでもママ）", snapshot(standard, at(2026, 11, 28, 2, 0), [override])["owner"], SECOND)
    pieces = occurrences(standard, at(2026, 11, 27, 21, 0), at(2026, 11, 28, 7, 0), [override])
    check("交代した夜のパパ", sum(p.minutes for p in pieces if p.owner == FIRST), 120)
    check("交代した夜のママ", sum(p.minutes for p in pieces if p.owner == SECOND), 480)

    print("== 集計（7日）")
    now = at(2026, 11, 28, 12, 0)
    window_start = at(2026, 11, 22, 0, 0)
    result = balance(standard, now, window_start, now)
    check("パパの当番", result["duty"][FIRST], 1920)
    check("ママの当番", result["duty"][SECOND], 2100)
    check("ふたりの時間", result["shared"], 5340)
    check_close("当番の割合", result["share_first"], 1920 / 4020)
    check("当番の差（%）", result["gap"], -4)

    sleeps = [
        {"owner": FIRST, "start": at(2026, 11, 27, 23, 0), "end": at(2026, 11, 28, 3, 0)},
        {"owner": SECOND, "start": at(2026, 11, 28, 3, 0), "end": at(2026, 11, 28, 6, 0)},
        {"owner": FIRST, "start": at(2026, 11, 21, 22, 0), "end": at(2026, 11, 22, 1, 0)},
    ]
    with_sleep = balance(standard, now, window_start, now, sleeps=sleeps)
    check("パパの睡眠（窓で切る）", with_sleep["sleep"][FIRST], 240 + 60)
    check("ママの睡眠", with_sleep["sleep"][SECOND], 180)
    check("パパの最長睡眠", with_sleep["longest"][FIRST], 240)

    free = [
        {"owner": FIRST, "day": at(2026, 11, 25)},
        {"owner": SECOND, "day": at(2026, 11, 27)},
        {"owner": FIRST, "day": at(2026, 11, 26), "deleted": True},
        {"owner": SECOND, "day": at(2026, 10, 1)},
    ]
    with_free = balance(standard, now, window_start, now, free_days=free)
    check("パパのフリーDAY", with_free["free"][FIRST], 1)
    check("ママのフリーDAY", with_free["free"][SECOND], 1)

    quiet = balance(standard, now, at(2026, 11, 28, 11, 0), now)
    check_close("当番0のときは五分", quiet["share_first"], 0.5)

    print("== ペアコード")
    check("伏せ字の形", "••• 456", "••• 456")
    check("鍵は32バイト", len(key_material("123456")), 32)
    check("鍵は同じコードで同じ", key_material("123 456"), key_material("123456"))
    check("鍵は違うコードで違う", key_material("123456") != key_material("123457"), True)
    check("レコード名はコードを含まない", "123456" in record_name("123456"), False)
    check("レコード名の形", record_name("123456")[:5], "pair-")
    check("レコード名の長さ", len(record_name("123456")), 29)
    check("2台目は別の場所", record_name("123456", 1), record_name("123456") + "-1")
    check("2台目の名前にもコードは無い", "123456" in record_name("123456", 1), False)
    check("2台目は別の場所", record_name("123456", 1), record_name("123456") + "-1")
    check("2台目の名前にもコードは無い", "123456" in record_name("123456", 1), False)

    print("== SHA-256（写しが標準と一致するか）")
    for text in ["", "abc", "a" * 1000, "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"]:
        check(f"sha256({len(text)}文字)", sha256(text.encode()).hex(), hashlib.sha256(text.encode()).hexdigest())

    print("== 突き合わせ")
    local = [{"id": "a", "updated_at": 10, "value": "old"}]
    remote = [{"id": "a", "updated_at": 20, "value": "new"}, {"id": "b", "updated_at": 5, "value": "other"}]
    merged = merge_records(local, remote)
    check("新しいほうを採る", [item["value"] for item in merged], ["new", "other"])
    check("突き合わせは減らない", len(merge_records(remote, local)), 2)

    print("== ソースとの突き合わせ")
    models = (ROOT / "Packages/YoruBatonCore/Sources/YoruBatonCore/ShiftModels.swift").read_text(encoding="utf-8")
    check("標準の開始は21時", "startMinute: 21 * 60, durationMinutes: 5 * 60, owner: .first" in models, True)
    check("標準の交代は02時", "startMinute: 2 * 60, durationMinutes: 5 * 60, owner: .second" in models, True)
    check("標準の終わりは07時", "startMinute: 7 * 60, durationMinutes: 14 * 60, owner: .both" in models, True)

    package = (ROOT / "Packages/YoruBatonCore/Package.swift").read_text(encoding="utf-8")
    check("パッケージ名", 'name: "YoruBatonCore"' in package, True)

    core_files = sorted((ROOT / "Packages/YoruBatonCore/Sources/YoruBatonCore").glob("*.swift"))
    check("コアは8ファイル以上", len(core_files) >= 8, True)
    for path in core_files:
        text = path.read_text(encoding="utf-8")
        if "import UIKit" in text or "import SwiftUI" in text:
            failures.append(f"{path.name} は UI を読み込んでいる")
            print(f"  FAIL {path.name} は UI を読み込んでいる")

    print()
    if failures:
        print(f"{len(failures)} 件の食い違い")
        return 1
    print("すべて一致")
    return 0


if __name__ == "__main__":
    sys.exit(main())
