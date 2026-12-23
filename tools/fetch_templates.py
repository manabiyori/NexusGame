"""Godot の Windows 用書き出しテンプレート（x86_64）だけを取り出して入れる。

公式の tpz（約1.3GB）を丸ごと落とさず、HTTP の Range で必要な部分（約70MB の通信、入れた後 約200MB）だけ読む。
使い方: python -I tools/fetch_templates.py <入れ先フォルダ>            … Windows 用
        python -I tools/fetch_templates.py <入れ先フォルダ> --android  … Android 用（android_debug.apk / android_release.apk）
"""
import io
import os
import sys
import urllib.request
import zipfile

VERSION = "4.8-stable"
URL = "https://github.com/godotengine/godot/releases/download/%s/Godot_v%s_export_templates.tpz" % (VERSION, VERSION)
WANT = ["version.txt", "windows_release_x86_64.exe", "windows_debug_x86_64.exe",
        "windows_release_x86_64_console.exe", "windows_debug_x86_64_console.exe"]
WANT_ANDROID = ["version.txt", "android_debug.apk", "android_release.apk"]


class HttpFile(io.RawIOBase):
    def __init__(self, url):
        head = urllib.request.urlopen(urllib.request.Request(url, method="HEAD"))
        self.url = head.geturl()
        self.size = int(head.headers["Content-Length"])
        self.pos = 0

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, off, whence=0):
        self.pos = off if whence == 0 else (self.pos + off if whence == 1 else self.size + off)
        return self.pos

    def readinto(self, b):
        n = min(len(b), self.size - self.pos)
        if n <= 0:
            return 0
        req = urllib.request.Request(self.url, headers={"Range": "bytes=%d-%d" % (self.pos, self.pos + n - 1)})
        data = urllib.request.urlopen(req).read()
        b[:len(data)] = data
        self.pos += len(data)
        return len(data)


def main():
    dest = sys.argv[1]
    want = WANT_ANDROID if "--android" in sys.argv[2:] else WANT
    os.makedirs(dest, exist_ok=True)
    z = zipfile.ZipFile(io.BufferedReader(HttpFile(URL), 4 << 20))
    for name in want:
        info = z.getinfo("templates/" + name)
        out = os.path.join(dest, name)
        print("取り出し: %s (%d MB)" % (name, info.file_size // (1 << 20)))
        with z.open(info) as src, open(out, "wb") as dst:
            while True:
                chunk = src.read(1 << 20)
                if not chunk:
                    break
                dst.write(chunk)
    print("完了:", dest)


if __name__ == "__main__":
    main()
