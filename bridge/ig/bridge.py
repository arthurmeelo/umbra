import json
import os
import random
import socket
import threading
import time
from pathlib import Path

from instagrapi import Client
from instagrapi.exceptions import (
    BadPassword,
    ChallengeRequired,
    ClientThrottledError,
    FeedbackRequired,
    LoginRequired,
    PleaseWaitFewMinutes,
    TwoFactorRequired,
)

STATE_DIR = Path.home() / ".local/state/umbra/ig"
SESSION = STATE_DIR / "session.json"
ACCOUNT = STATE_DIR / "account"
SOCK = Path(os.environ.get("XDG_RUNTIME_DIR", str(STATE_DIR))) / "umbra-ig.sock"
INBOX_EVERY = 45
THREAD_EVERY = 30
PAUSE = 15 * 60


class Bridge:
    def __init__(self):
        STATE_DIR.mkdir(parents=True, exist_ok=True, mode=0o700)
        self.cl = Client()
        self.cl.delay_range = [1, 3]
        self.cl.challenge_code_handler = self.wait_code
        self.lock = threading.Lock()
        self.conns = []
        self.state = {"t": "state", "state": "connecting"}
        self.code = None
        self.code_ready = threading.Event()
        self.pending = None
        self.threads = []
        self.last_seen = {}
        self.cache = {}
        self.open_id = ""
        self.paused_until = 0
        self.wake = threading.Event()

    def set_state(self, state, **extra):
        self.state = {"t": "state", "state": state, **extra}
        self.broadcast(self.state)

    def wait_code(self, username, choice):
        self.code_ready.clear()
        self.set_state("challenge", via=str(choice))
        self.code_ready.wait(600)
        return self.code or ""

    def save(self):
        self.cl.dump_settings(SESSION)
        os.chmod(SESSION, 0o600)
        ACCOUNT.write_text(self.cl.username or "")

    def resume(self):
        if not SESSION.exists() or not ACCOUNT.exists():
            return self.set_state("loggedout")
        try:
            self.cl.load_settings(SESSION)
        except Exception:
            return self.set_state("loggedout", reason="A sessão salva não abriu, entre de novo")
        self.cl.username = ACCOUNT.read_text().strip()
        self.set_state("ready", user=self.cl.username)
        self.wake.set()

    def login(self, user, password, code=""):
        try:
            self.cl.login(user, password, verification_code=code)
            self.pending = None
            self.save()
            self.set_state("ready", user=self.cl.username)
            self.wake.set()
        except TwoFactorRequired:
            self.pending = (user, password)
            self.set_state("twofactor")
        except BadPassword:
            self.set_state("loggedout", reason="Usuário ou senha incorretos")
        except (PleaseWaitFewMinutes, ClientThrottledError, FeedbackRequired):
            self.set_state("loggedout", reason="O Instagram pediu para esperar alguns minutos")
        except Exception as e:
            self.set_state("loggedout", reason=str(e)[:200])

    def logout(self):
        try:
            self.cl.logout()
        except Exception:
            pass
        SESSION.unlink(missing_ok=True)
        ACCOUNT.unlink(missing_ok=True)
        self.cl = Client()
        self.cl.delay_range = [1, 3]
        self.cl.challenge_code_handler = self.wait_code
        self.threads, self.last_seen, self.cache = [], {}, {}
        self.broadcast({"t": "threads", "threads": []})
        self.set_state("loggedout")

    def guarded(self, fn, *args):
        if time.time() < self.paused_until or self.state["state"] != "ready":
            return None
        try:
            with self.lock:
                return fn(*args)
        except (PleaseWaitFewMinutes, ClientThrottledError, FeedbackRequired):
            self.paused_until = time.time() + PAUSE
            self.set_state("ready", user=self.cl.username, paused=int(self.paused_until))
        except LoginRequired:
            self.set_state("loggedout", reason="A sessão expirou, entre de novo")
        except (ChallengeRequired, TwoFactorRequired):
            self.set_state("loggedout", reason="O Instagram pediu verificação: confirme no app e entre de novo")
        except Exception as e:
            self.broadcast({"t": "error", "error": str(e)[:200]})
        return None

    def names(self, thread):
        return {str(u.pk): u.full_name or u.username for u in thread.users}

    def describe(self, m):
        kind, text, image, url = "text", m.text or "", "", ""
        t = m.item_type or ""
        if t == "like":
            text = "❤️"
        elif t == "link" and m.link:
            text = m.link.text or str(m.link.link_context.link_url if m.link.link_context else "")
        elif t == "media" and m.media:
            kind = "video" if m.media.media_type == 2 else "image"
            image = str(m.media.thumbnail_url or "")
            url = str(m.media.video_url or "")
        elif t in ("clip", "media_share", "xma_media_share", "xma_clip") or m.clip or m.media_share or m.xma_share:
            share = m.clip or m.media_share
            kind = "share"
            if share:
                image = str(share.thumbnail_url or "")
                url = f"https://www.instagram.com/{'reel' if m.clip else 'p'}/{share.code}/"
                text = text or share.caption_text or ""
            elif m.xma_share:
                image = str(m.xma_share.preview_url or "")
                url = str(m.xma_share.video_url or m.xma_share.preview_url or "")
                text = text or (m.xma_share.title or "")
        elif t == "voice_media":
            kind = "audio"
            raw = (m.media.audio_url if m.media else None)
            url = str(raw or "")
        elif t == "animated_media" and m.animated_media:
            kind = "image"
            image = (m.animated_media.get("images", {}).get("fixed_height", {}) or {}).get("url", "")
        elif t in ("raven_media", "visual_media"):
            kind, text = "text", "📷 Foto temporária (veja no app)"
        elif t in ("story_share", "reel_share"):
            kind, text = "text", text or "📖 Story"
        elif not text:
            text = f"[{t}]" if t else ""
        return kind, text, image, url

    def message(self, m, names):
        kind, text, image, url = self.describe(m)
        mine = bool(m.is_sent_by_viewer) or str(m.user_id) == str(self.cl.user_id)
        return {
            "id": str(m.id),
            "fromMe": mine,
            "sender": "" if mine else names.get(str(m.user_id), ""),
            "text": text,
            "time": int(m.timestamp.timestamp()),
            "kind": kind,
            "image": image,
            "url": url,
        }

    def preview(self, msg):
        label = {"image": "📷 Foto", "video": "🎥 Vídeo", "audio": "🎤 Áudio", "share": "🔗 Publicação"}.get(msg["kind"], "")
        return " · ".join(s for s in (label, msg["text"]) if s)

    def poll_inbox(self):
        threads = self.guarded(lambda: self.cl.direct_threads(amount=20, thread_message_limit=10))
        if threads is None:
            return
        out, first = [], not self.last_seen
        for th in threads:
            names = self.names(th)
            msgs = [self.message(m, names) for m in reversed(th.messages)]
            last = msgs[-1] if msgs else None
            merged = {m["id"]: m for m in self.cache.get(th.id, []) + msgs}
            self.cache[th.id] = sorted(merged.values(), key=lambda m: m["time"])[-40:]
            name = th.thread_title or ", ".join(names.values()) or "Instagram"
            mine = th.last_seen_at.get(str(self.cl.user_id))
            unread = bool(last and not last["fromMe"] and (mine is None or last["time"] > mine.timestamp.timestamp()))
            entry = {
                "id": th.id,
                "name": name,
                "group": len(th.users) > 1,
                "muted": bool(th.muted),
                "avatar": str(th.users[0].profile_pic_url) if len(th.users) == 1 and th.users[0].profile_pic_url else "",
                "last": self.preview(last) if last else "",
                "lastMe": bool(last and last["fromMe"]),
                "time": int(th.last_activity_at.timestamp()),
                "unread": unread,
            }
            out.append(entry)
            if last and not first and self.last_seen.get(th.id) != last["id"] and not last["fromMe"]:
                self.broadcast({"t": "message", "thread": th.id, "name": name, "group": entry["group"], "muted": entry["muted"], "message": last})
            if last:
                self.last_seen[th.id] = last["id"]
        self.threads = out
        self.broadcast({"t": "threads", "threads": out})

    def poll_thread(self, thread_id, mark_seen=False):
        th = self.guarded(self.cl.direct_thread, int(thread_id), 40)
        if th is None:
            return
        names = self.names(th)
        msgs = [self.message(m, names) for m in reversed(th.messages)]
        self.cache[thread_id] = msgs
        self.broadcast({"t": "messages", "thread": thread_id, "messages": msgs})
        if msgs:
            self.last_seen[thread_id] = msgs[-1]["id"]
        if mark_seen and any(t["id"] == thread_id and t["unread"] for t in self.threads):
            self.guarded(self.cl.direct_send_seen, int(thread_id))
            for t in self.threads:
                if t["id"] == thread_id:
                    t["unread"] = False
            self.broadcast({"t": "threads", "threads": self.threads})

    def send(self, thread_id, text):
        sent = self.guarded(self.cl.direct_send, text, [], [int(thread_id)])
        if sent is not None:
            self.poll_thread(thread_id)
            self.poll_inbox()

    def loop(self):
        self.resume()
        next_inbox = next_thread = 0.0
        while True:
            self.wake.wait(5)
            self.wake.clear()
            if self.state["state"] != "ready":
                continue
            now = time.time()
            if now >= next_inbox:
                self.poll_inbox()
                next_inbox = now + INBOX_EVERY + random.uniform(-5, 10)
            if self.open_id and now >= next_thread:
                self.poll_thread(self.open_id)
                next_thread = now + THREAD_EVERY + random.uniform(-3, 6)

    def handle(self, conn, req):
        t = req.get("t")
        if t == "login":
            threading.Thread(target=self.login, args=(req.get("user", "").strip(), req.get("password", "")), daemon=True).start()
        elif t == "code":
            code = "".join(c for c in req.get("code", "") if c.isdigit())
            if self.state["state"] == "challenge":
                self.code = code
                self.code_ready.set()
            elif self.pending:
                user, password = self.pending
                threading.Thread(target=self.login, args=(user, password, code), daemon=True).start()
        elif t == "open":
            self.open_id = req.get("thread", "")
            if self.open_id in self.cache:
                self.write(conn, {"t": "messages", "thread": self.open_id, "messages": self.cache[self.open_id]})
            if self.open_id:
                threading.Thread(target=self.poll_thread, args=(self.open_id, True), daemon=True).start()
        elif t == "close":
            self.open_id = ""
        elif t == "send" and req.get("text", "").strip():
            threading.Thread(target=self.send, args=(req.get("thread", ""), req["text"].strip()), daemon=True).start()
        elif t == "logout":
            threading.Thread(target=self.logout, daemon=True).start()

    def write(self, conn, obj):
        try:
            conn.sendall((json.dumps(obj, ensure_ascii=False) + "\n").encode())
        except OSError:
            pass

    def broadcast(self, obj):
        for c in list(self.conns):
            self.write(c, obj)

    def client(self, conn):
        self.conns.append(conn)
        self.write(conn, self.state)
        self.write(conn, {"t": "threads", "threads": self.threads})
        buf = b""
        try:
            while chunk := conn.recv(65536):
                buf += chunk
                *lines, buf = buf.split(b"\n")
                for line in lines:
                    try:
                        self.handle(conn, json.loads(line))
                    except (ValueError, AttributeError):
                        pass
        except OSError:
            pass
        finally:
            self.conns.remove(conn)
            conn.close()

    def orphan_guard(self, parent):
        while os.getppid() == parent:
            time.sleep(2)
        os._exit(0)

    def serve(self):
        threading.Thread(target=self.orphan_guard, args=(os.getppid(),), daemon=True).start()
        SOCK.unlink(missing_ok=True)
        srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        srv.bind(str(SOCK))
        os.chmod(SOCK, 0o600)
        srv.listen()
        threading.Thread(target=self.loop, daemon=True).start()
        while True:
            conn, _ = srv.accept()
            threading.Thread(target=self.client, args=(conn,), daemon=True).start()


if __name__ == "__main__":
    Bridge().serve()
