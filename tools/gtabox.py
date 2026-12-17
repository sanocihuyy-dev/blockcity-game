#!/usr/bin/env python3
# GTABOX - tools upload & build untuk Termux
import os, sys, json, time, base64, zipfile, glob, tempfile, subprocess, shutil
import urllib.request, urllib.error

API = "https://api.github.com"
CFG = os.path.expanduser("~/.gtabox.json")
REPO = "blockcity-game"


def load():
    try:
        return json.load(open(CFG))
    except Exception:
        return None


def api(method, path, token, body=None):
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(url, method=method)
    req.add_header("Authorization", "Bearer " + token)
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("User-Agent", "gtabox")
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, data=data, timeout=90) as r:
            txt = r.read().decode()
            return r.status, (json.loads(txt) if txt else {})
    except urllib.error.HTTPError as e:
        txt = e.read().decode(errors="ignore")
        try:
            return e.code, json.loads(txt)
        except Exception:
            return e.code, {"message": txt}
    except Exception as e:
        return 0, {"message": str(e)}


def daftar():
    print("=== DAFTAR ===")
    t = input("Github token : ").strip()
    code, me = api("GET", "/user", t)
    if code != 200:
        print("Token salah / tidak ada internet:", me.get("message"))
        return None
    cfg = {"token": t, "user": me["login"]}
    json.dump(cfg, open(CFG, "w"))
    print("Login sebagai", me["login"])
    return cfg


def find_zip():
    dirs = ["/sdcard/Download", "/sdcard/download", "/storage/emulated/0/Download",
            os.path.expanduser("~/storage/downloads")]
    zs = []
    for d in dirs:
        zs += glob.glob(d + "/*.zip")
    return max(zs, key=os.path.getmtime) if zs else None


def upload_git(cfg, root, br):
    t, u = cfg["token"], cfg["user"]
    work = tempfile.mkdtemp()
    repo = os.path.join(work, "r")
    url = f"https://{u}:{t}@github.com/{u}/{REPO}.git"
    def run(*a, cwd=None):
        r = subprocess.run(list(a), cwd=cwd, capture_output=True, text=True)
        if r.returncode != 0:
            print("Gagal:", " ".join(a[:3]), (r.stderr or r.stdout)[-300:].replace(t, "***"))
            return False
        return True
    print("Menyalin lewat git (lebih stabil untuk file besar)...")
    if not run("git", "clone", "--depth", "1", url, repo):
        return False
    shutil.copytree(root, repo, dirs_exist_ok=True, ignore=shutil.ignore_patterns(".git"))
    run("git", "config", "user.email", "gtabox@local", cwd=repo)
    run("git", "config", "user.name", "gtabox", cwd=repo)
    if not run("git", "add", "-A", cwd=repo):
        return False
    run("git", "commit", "-m", "upload via gtabox", cwd=repo)
    print("Push... (file besar, tunggu)")
    if not run("git", "push", "origin", "HEAD:" + br, cwd=repo):
        print("Token perlu scope: repo + workflow")
        return False
    print("Upload sukses! Build otomatis jalan. Cek menu 3 (Status).")
    return True


def find_parts():
    dirs = ["/sdcard/Download", "/sdcard/download", "/storage/emulated/0/Download", os.path.expanduser("~/storage/downloads")]
    found = []
    for n in ["blockcity_assets.zip", "blockcity_hd.zip", "blockcity_code.zip"]:
        for d in dirs:
            p = os.path.join(d, n)
            if os.path.exists(p):
                found.append(p)
                break
    return found


def upload(cfg):
    t, u = cfg["token"], cfg["user"]
    parts = find_parts()
    tmp = tempfile.mkdtemp()
    if parts:
        for p in parts:
            print("Zip:", os.path.basename(p))
            zipfile.ZipFile(p).extractall(tmp)
        root = tmp
    else:
        z = find_zip()
        if not z:
            print("Tidak ada zip di sdcard/Download. (Sudah termux-setup-storage?)")
            return
        print("Zip:", z)
        zipfile.ZipFile(z).extractall(tmp)
        items = [i for i in os.listdir(tmp) if i != "__MACOSX"]
        root = os.path.join(tmp, items[0]) if len(items) == 1 and os.path.isdir(os.path.join(tmp, items[0])) else tmp
    code, _ = api("GET", f"/repos/{u}/{REPO}", t)
    if code == 404:
        print("Membuat repo", REPO)
        api("POST", "/user/repos", t, {"name": REPO, "private": False, "auto_init": True})
        time.sleep(3)
    code, repo = api("GET", f"/repos/{u}/{REPO}", t)
    if code != 200:
        print("Gagal akses repo:", repo.get("message"))
        return
    br = repo["default_branch"]
    if shutil.which("git"):
        if upload_git(cfg, root, br):
            return
        print("Git gagal, coba lewat API...")
    code, ref = api("GET", f"/repos/{u}/{REPO}/git/ref/heads/{br}", t)
    if code != 200:
        print("Gagal baca branch:", ref.get("message"))
        return
    parent = ref["object"]["sha"]
    files = []
    for d, _, fs in os.walk(root):
        for f in fs:
            p = os.path.join(d, f)
            rel = os.path.relpath(p, root).replace(os.sep, "/")
            if not rel.startswith(".git/"):
                files.append((p, rel))
    entries = []
    for i, (p, rel) in enumerate(files):
        b = base64.b64encode(open(p, "rb").read()).decode()
        code, blob = api("POST", f"/repos/{u}/{REPO}/git/blobs", t, {"content": b, "encoding": "base64"})
        if code >= 300:
            print("\nGagal upload", rel, blob.get("message"))
            return
        entries.append({"path": rel, "mode": "100644", "type": "blob", "sha": blob["sha"]})
        print(f"\r[{i+1}/{len(files)}] {rel[:45]:45}", end="", flush=True)
    print()
    code, tree = api("POST", f"/repos/{u}/{REPO}/git/trees", t, {"tree": entries})
    if code >= 300:
        print("Gagal tree:", tree.get("message"), "\n(Token perlu scope: repo + workflow)")
        return
    code, cm = api("POST", f"/repos/{u}/{REPO}/git/commits", t,
                   {"message": "upload via gtabox", "tree": tree["sha"], "parents": [parent]})
    code, r = api("PATCH", f"/repos/{u}/{REPO}/git/refs/heads/{br}", t, {"sha": cm["sha"], "force": True})
    if code >= 300:
        print("Gagal push:", r.get("message"), "\n(Token perlu scope: repo + workflow)")
        return
    print("Upload sukses! Build otomatis jalan. Cek menu 3 (Status).")


def latest_run(cfg):
    code, d = api("GET", f"/repos/{cfg['user']}/{REPO}/actions/runs?per_page=1", cfg["token"])
    runs = d.get("workflow_runs", []) if code == 200 else []
    return runs[0] if runs else None


def status(cfg):
    t, u = cfg["token"], cfg["user"]
    try:
        while True:
            os.system("clear")
            r = latest_run(cfg)
            if not r:
                print("Belum ada build.")
            else:
                print(f"Build #{r['run_number']}  status={r['status']}  hasil={r.get('conclusion') or '-'}\n")
                code, j = api("GET", f"/repos/{u}/{REPO}/actions/runs/{r['id']}/jobs", t)
                for job in j.get("jobs", []):
                    for s in job.get("steps", []):
                        if s["status"] == "completed":
                            ic = "OK" if s.get("conclusion") in ("success", "skipped") else "XX"
                        else:
                            ic = ">>" if s["status"] == "in_progress" else ".."
                        print(f" [{ic}] {s['name']}")
                if r["status"] == "completed":
                    print("\nSelesai. Enter untuk kembali.")
                    input()
                    return
            print("\n(refresh tiap 5 detik, Ctrl+C = kembali)")
            time.sleep(5)
    except KeyboardInterrupt:
        return


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


def get_log(cfg, job_id):
    url = f"{API}/repos/{cfg['user']}/{REPO}/actions/jobs/{job_id}/logs"
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + cfg["token"], "User-Agent": "gtabox"})
    try:
        return urllib.request.build_opener(NoRedirect).open(req).read().decode(errors="ignore")
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307):
            return urllib.request.urlopen(e.headers["Location"], timeout=90).read().decode(errors="ignore")
    return ""


def cek_error(cfg):
    r = latest_run(cfg)
    if not r:
        print("Belum ada build.")
        return
    code, j = api("GET", f"/repos/{cfg['user']}/{REPO}/actions/runs/{r['id']}/jobs", cfg["token"])
    for job in j.get("jobs", []):
        if job.get("conclusion") != "failure":
            continue
        log = get_log(cfg, job["id"])
        out = "/sdcard/Download/gtabox_log.txt"
        try:
            open(out, "w").write(log)
            print("Log lengkap disimpan:", out)
        except Exception:
            pass
        keys = ("error", "ERROR", "Parse", "failed", "Failed", "Invalid")
        lines = [l for l in log.splitlines() if any(k in l for k in keys)]
        print("\n--- ERROR TERAKHIR ---")
        print("\n".join(lines[-25:]) or "(tidak ketemu baris error, lihat log lengkap)")
        return
    print(f"Build #{r['run_number']}: tidak ada error ({r['status']}/{r.get('conclusion')}).")


def install(cfg):
    code, rel = api("GET", f"/repos/{cfg['user']}/{REPO}/releases/latest", cfg["token"])
    if code != 200:
        print("Belum ada APK jadi. Tunggu build selesai (menu 3).")
        return
    a = next((x for x in rel.get("assets", []) if x["name"].endswith(".apk")), None)
    if not a:
        print("Release tidak punya APK.")
        return
    dest = "/sdcard/Download/BlockCity.apk"
    print("Download", rel.get("name"), "...")

    def hook(n, bs, total):
        if total > 0:
            print(f"\r{min(100, n*bs*100//total)}%", end="", flush=True)
    for attempt in range(3):
        urllib.request.urlretrieve(a["browser_download_url"], dest, hook)
        size = os.path.getsize(dest)
        if size == a.get("size", size):
            break
        print(f"\nUnduhan belum utuh ({size} dari {a['size']} byte), coba lagi...")
    else:
        print("Gagal mengunduh APK secara utuh. Coba lagi dengan WiFi.")
        return
    print("\nTersimpan:", dest, f"({os.path.getsize(dest)//1048576} MB, utuh)")
    subprocess.run(["termux-open", "--content-type", "application/vnd.android.package-archive", dest])


def main():
    cfg = load() or daftar()
    if not cfg:
        return
    while True:
        os.system("clear")
        print("=== GTABOX ===  (" + cfg["user"] + ")\n")
        print("1) Upload ke github (auto unzip sdcard/downloads)")
        print("2) Install game (install yg udah jadi)")
        print("3) Status (pantau status build, auto refresh 5s)")
        print("4) Cek error")
        print("5) Keluar\n")
        p = input("Pilih : ").strip()
        if p == "1":
            upload(cfg)
        elif p == "2":
            install(cfg)
        elif p == "3":
            status(cfg)
            continue
        elif p == "4":
            cek_error(cfg)
        elif p == "5":
            return
        input("\nEnter untuk lanjut...")


if __name__ == "__main__":
    main()
