#!/usr/bin/env python3
"""Dựng repo Sileo từ các file .deb.

    python3 repo/build.py <thư mục chứa .deb> <thư mục kết quả> <chủ/tên repo GitHub>

Kết quả là một trang tĩnh: Release, Packages, các file .deb, trang giới thiệu và phần mô tả cho Sileo.
Địa chỉ trang được suy ra từ tên repo, nên ai fork về cũng dùng được ngay.
"""
import bz2, email.utils, gzip, hashlib, html, json, lzma, re, shutil, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
debs, site, github = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
owner, name = github.split("/")
url = f"https://{owner.lower()}.github.io/" + ("" if name.lower() == f"{owner.lower()}.github.io" else f"{name}/")
source = f"https://github.com/{github}"

(site / "debs").mkdir(parents=True)

# --- Packages: thông tin của từng gói, cộng thêm phần chỉ repo mới biết
# Mỗi tweak: thư mục chứa icon, banner, mô tả; nơi đặt trên trang; màu; điều kiện.
TWEAKS = {
    "com.aodx.tweak": {"repo": HERE, "changelog": HERE.parent / "CHANGELOG.md", "to": "", "icon": "CydiaIcon.png",
                       "web": "", "tint": "#2F5BE7", "code": ""},
    "com.law.shortdate": {"repo": HERE.parent / "ShortDate/repo", "changelog": HERE.parent / "ShortDate/CHANGELOG.md", "to": "shortdate/",
                          "icon": "icon.png", "web": "#short-date", "tint": "#2F6FC4", "code": "/tree/main/ShortDate"},
    "com.law.lockrecorder": {"repo": HERE.parent / "LockRecorder/repo", "changelog": HERE.parent / "LockRecorder/CHANGELOG.md", "to": "lockrecorder/",
                             "icon": "icon.png", "web": "#lock-recorder", "tint": "#E0362C", "code": "/tree/main/LockRecorder"},
}
entries, files, version = [], {package: {} for package in TWEAKS}, {}
for deb in sorted(debs.glob("*.deb")):
    data = deb.read_bytes()
    control = subprocess.run(["dpkg-deb", "-f", str(deb)], capture_output=True, check=True).stdout.decode().strip()
    fields = dict(line.split(": ", 1) for line in control.splitlines() if re.match(r"[A-Za-z-]+: ", line))
    shutil.copy(deb, site / "debs" / deb.name)
    package = fields["Package"]
    tweak = TWEAKS[package]
    files[package][fields["Architecture"]] = deb.name
    version[package] = fields["Version"]
    entries.append("\n".join([
        control,
        f"Filename: ./debs/{deb.name}",
        f"Size: {len(data)}",
        f"MD5sum: {hashlib.md5(data).hexdigest()}",
        f"SHA256: {hashlib.sha256(data).hexdigest()}",
        f"Homepage: {source}{tweak['code']}",
        f"Icon: {url}{tweak['to']}{tweak['icon']}",
        f"Depiction: {url}{tweak['web']}",
        f"SileoDepiction: {url}{tweak['to']}depiction.json",
    ]))
missing = [f"{package} ({arch})" for package in TWEAKS for arch in ("iphoneos-arm64e", "iphoneos-arm64") if arch not in files[package]]
if missing:
    sys.exit(f"Thiếu gói {', '.join(missing)}")
packages = ("\n\n".join(entries) + "\n").encode()
index = {
    "Packages": packages,
    "Packages.gz": gzip.compress(packages, 9, mtime=0),
    "Packages.bz2": bz2.compress(packages, 9),
    "Packages.xz": lzma.compress(packages),
}
for file, data in index.items():
    (site / file).write_bytes(data)

# --- Release: giới thiệu repo và mã kiểm tra của các file Packages
release = [
    "Origin: Always On Screen",
    "Label: Always On Screen",
    "Suite: stable",
    "Version: 1.0",
    "Codename: ios",
    "Architectures: iphoneos-arm64 iphoneos-arm64e",
    "Components: main",
    "Description: Tweak cho iPhone trên iOS 15 và 16, của Law: Always On Screen, Short Date, Lock Recorder.",
    f"Date: {email.utils.formatdate(usegmt=True).replace('GMT', 'UTC')}",
]
for title, algorithm in (("MD5Sum", hashlib.md5), ("SHA256", hashlib.sha256)):
    release.append(f"{title}:")
    release += [f" {algorithm(data).hexdigest()} {len(data)} {file}" for file, data in index.items()]
(site / "Release").write_text("\n".join(release) + "\n", encoding="utf-8")

# --- Trang mô tả trong Sileo
def text(title, value): return {"class": "DepictionTableTextView", "title": title, "text": value}
def link(title, action): return {"class": "DepictionTableButtonView", "title": title, "action": action, "openExternal": 1}
def markdown(value): return {"class": "DepictionMarkdownView", "markdown": value}
def page(tab, views): return {"class": "DepictionStackView", "tabname": tab, "views": views}
line = {"class": "DepictionSeparatorView"}

latest = {}
for package, tweak in TWEAKS.items():
    changes = [(v, re.findall(r"^- (.+)$", body, re.M)) for v, body in
               re.findall(r"^## (\S+)\n(.*?)(?=^## |\Z)", tweak["changelog"].read_text(encoding="utf-8"), re.M | re.S)]
    # Bản mới có thể đã ghi trong CHANGELOG.md nhưng chưa build xong: chỉ kể tới bản đang phát hành.
    names = [v for v, _ in changes]
    if version[package] in names:
        changes = changes[names.index(version[package]):]
    else:
        print(f"::warning::{tweak['changelog'].relative_to(HERE.parent)} chưa có mục cho bản {version[package]}")
    latest[package] = "\n".join(f"<li>{html.escape(item)}</li>" for item in changes[0][1])
    code, folder = source + tweak["code"], site / tweak["to"]
    folder.mkdir(exist_ok=True)
    (folder / "depiction.json").write_text(json.dumps({
        "class": "DepictionTabView",
        "minVersion": "0.4",
        "headerImage": f"{url}{tweak['to']}banner.png",
        "tintColor": tweak["tint"],
        "tabs": [
            page("Chi tiết", [
                markdown((tweak["repo"] / "depiction.vi.md").read_text(encoding="utf-8")),
                line,
                text("Phiên bản", version[package]), text("Yêu cầu", "iOS 15 hoặc 16"), text("Tác giả", "Law"),
                link("Mã nguồn trên GitHub", code), link("Báo lỗi", f"{source}/issues"),
            ]),
            page("Thay đổi", [markdown("\n\n".join(f"### {v}\n" + "\n".join(f"- {c}" for c in items) for v, items in changes))]),
            page("English", [markdown((tweak["repo"] / "depiction.en.md").read_text(encoding="utf-8")), line, link("Source code on GitHub", code)]),
        ],
    }, ensure_ascii=False, indent=1), encoding="utf-8")
    shutil.copy(tweak["repo"] / "icon.png", folder / tweak["icon"])
    shutil.copy(tweak["repo"] / "banner.png", folder / "banner.png")

# --- Trang giới thiệu
content = (HERE / "index.html").read_text(encoding="utf-8")
values = {"URL": url, "SOURCE": source, "CHANGES": latest["com.aodx.tweak"]}
for prefix, package in (("", "com.aodx.tweak"), ("SD_", "com.law.shortdate"), ("LR_", "com.law.lockrecorder")):
    values |= {prefix + "VERSION": version[package], prefix + "ROOTHIDE": f"debs/{files[package]['iphoneos-arm64e']}",
               prefix + "ROOTLESS": f"debs/{files[package]['iphoneos-arm64']}"}
for key, value in values.items():
    content = content.replace("{{" + key + "}}", value)
(site / "index.html").write_text(content, encoding="utf-8")

print(f"Đã dựng repo {url}: " + ", ".join(f"{package} {v}" for package, v in version.items()))
