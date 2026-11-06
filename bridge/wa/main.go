package main

import (
	"bufio"
	"context"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"mime"
	"net"
	"net/http"
	"os"
	"os/signal"
	"path/filepath"
	"strings"
	"sync"
	"syscall"
	"time"

	_ "github.com/mattn/go-sqlite3"
	"github.com/skip2/go-qrcode"
	"go.mau.fi/whatsmeow"
	"go.mau.fi/whatsmeow/appstate"
	"go.mau.fi/whatsmeow/proto/waE2E"
	"go.mau.fi/whatsmeow/proto/waHistorySync"
	"go.mau.fi/whatsmeow/store"
	"go.mau.fi/whatsmeow/store/sqlstore"
	"go.mau.fi/whatsmeow/types"
	"go.mau.fi/whatsmeow/types/events"
	waLog "go.mau.fi/whatsmeow/util/log"
	"google.golang.org/protobuf/proto"
)

type Msg struct {
	ID     string `json:"id"`
	FromMe bool   `json:"fromMe"`
	Sender string `json:"sender"`
	Text   string `json:"text"`
	Time   int64  `json:"time"`
	Kind   string `json:"kind"`
	Thumb  string `json:"thumb,omitempty"`
	File   string `json:"file,omitempty"`
	Dur    int    `json:"dur,omitempty"`
	Path   string `json:"path,omitempty"`
}

type Chat struct {
	JID      string `json:"jid"`
	Name     string `json:"name"`
	Last     string `json:"last"`
	LastMe   bool   `json:"lastMe"`
	Time     int64  `json:"time"`
	Unread   int    `json:"unread"`
	Group    bool   `json:"group"`
	Muted    bool   `json:"muted"`
	Archived bool   `json:"archived"`
}

type bridge struct {
	ctx      context.Context
	cli      *whatsmeow.Client
	db       *sql.DB
	mu       sync.Mutex
	conns    map[net.Conn]*sync.Mutex
	state    map[string]any
	qrPath   string
	mediaDir string
	refresh  *time.Timer
	avatars  chan avatarReq
	devices  *sqlstore.Container
	log      waLog.Logger
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go func(parent int) {
		for range time.Tick(2 * time.Second) {
			if os.Getppid() != parent {
				stop()
				return
			}
		}
	}(os.Getppid())

	stateDir := filepath.Join(os.Getenv("HOME"), ".local/state/umbra/wa")
	mediaDir := filepath.Join(os.Getenv("HOME"), ".cache/umbra/wa")
	must(os.MkdirAll(stateDir, 0o700))
	must(os.MkdirAll(mediaDir, 0o700))
	runtime := os.Getenv("XDG_RUNTIME_DIR")
	if runtime == "" {
		runtime = stateDir
	}

	store.DeviceProps.RequireFullSync = proto.Bool(true)
	log := waLog.Stdout("wa", "WARN", false)
	dbPath := "file:" + filepath.Join(stateDir, "wa.db") + "?_foreign_keys=on&_journal_mode=WAL&_busy_timeout=5000"
	container, err := sqlstore.New(ctx, "sqlite3", dbPath, log)
	must(err)
	device, err := container.GetFirstDevice(ctx)
	must(err)

	db, err := sql.Open("sqlite3", dbPath)
	must(err)
	_, err = db.Exec(`
		DROP TABLE IF EXISTS umbra_messages;
		CREATE TABLE IF NOT EXISTS umbra_msgs (chat TEXT, id TEXT, from_me INT, sender TEXT, text TEXT, ts INT,
			kind TEXT DEFAULT 'text', thumb TEXT DEFAULT '', file TEXT DEFAULT '', dur INT DEFAULT 0, media BLOB, PRIMARY KEY (chat, id));
		CREATE INDEX IF NOT EXISTS umbra_msgs_chat_ts ON umbra_msgs (chat, ts);
		CREATE TABLE IF NOT EXISTS umbra_chats (jid TEXT PRIMARY KEY, name TEXT, unread INT DEFAULT 0);`)
	must(err)
	db.Exec(`ALTER TABLE umbra_chats ADD COLUMN muted_until INT DEFAULT 0`)
	db.Exec(`ALTER TABLE umbra_chats ADD COLUMN archived INT DEFAULT 0`)
	db.Exec(`DELETE FROM umbra_msgs WHERE chat LIKE '%@newsletter'`)

	b := &bridge{
		ctx:      ctx,
		cli:      whatsmeow.NewClient(device, log),
		db:       db,
		conns:    map[net.Conn]*sync.Mutex{},
		state:    map[string]any{"t": "state", "state": "connecting"},
		qrPath:   filepath.Join(runtime, "umbra-wa-qr.png"),
		mediaDir: mediaDir,
		devices:  container,
		log:      log,
		avatars:  make(chan avatarReq, 512),
	}
	go b.avatarWorker()
	b.cli.EmitAppStateEventsOnFullSync = true
	b.cli.AddEventHandler(b.onEvent)

	sock := filepath.Join(runtime, "umbra-wa.sock")
	os.Remove(sock)
	ln, err := net.Listen("unix", sock)
	must(err)
	defer os.Remove(sock)
	go b.serve(ln)

	b.connect()
	<-ctx.Done()
	ln.Close()
	b.cli.Disconnect()
}

func must(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, "umbra-wa:", err)
		os.Exit(1)
	}
}

func (b *bridge) connect() {
	if b.cli.Store.ID == nil {
		qr, _ := b.cli.GetQRChannel(b.ctx)
		go func() {
			for item := range qr {
				switch item.Event {
				case "code":
					if err := qrcode.WriteFile(item.Code, qrcode.Medium, 512, b.qrPath); err == nil {
						b.setState("qr", map[string]any{"qr": b.qrPath, "nonce": time.Now().UnixNano()})
					}
				case "success":
					os.Remove(b.qrPath)
					b.setState("connecting", nil)
				default:
					b.setState("loggedout", map[string]any{"reason": item.Event})
				}
			}
		}()
	}
	if err := b.cli.Connect(); err != nil {
		b.setState("offline", map[string]any{"reason": err.Error()})
	}
}

func (b *bridge) relink() {
	b.cli.Disconnect()
	b.cli.Store.Delete(b.ctx)
	b.cli = whatsmeow.NewClient(b.devices.NewDevice(), b.log)
	b.cli.EmitAppStateEventsOnFullSync = true
	b.cli.AddEventHandler(b.onEvent)
	b.db.Exec(`DELETE FROM umbra_msgs; DELETE FROM umbra_chats;`)
	os.RemoveAll(b.mediaDir)
	os.MkdirAll(b.mediaDir, 0o700)
	b.broadcast(b.chats())
	time.Sleep(time.Second)
	b.connect()
}

func (b *bridge) setState(state string, extra map[string]any) {
	m := map[string]any{"t": "state", "state": state}
	for k, v := range extra {
		m[k] = v
	}
	b.mu.Lock()
	b.state = m
	b.mu.Unlock()
	b.broadcast(m)
}

func (b *bridge) onEvent(evt any) {
	switch e := evt.(type) {
	case *events.Connected:
		b.setState("ready", nil)
		go b.syncNames()
		go b.syncChatSettings()
	case *events.Disconnected:
		b.setState("connecting", nil)
	case *events.LoggedOut:
		b.setState("loggedout", nil)
		go b.relink()
	case *events.Message:
		m, ok := b.store(e)
		if !ok {
			return
		}
		chat := b.chatKey(e.Info.Chat)
		if !e.Info.IsFromMe {
			b.db.Exec(`INSERT INTO umbra_chats (jid, unread) VALUES (?, 1) ON CONFLICT(jid) DO UPDATE SET unread = unread + 1`, chat)
			if e.Info.PushName != "" && !e.Info.IsGroup {
				b.db.Exec(`INSERT INTO umbra_chats (jid, name) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET name = COALESCE(name, excluded.name)`, chat, e.Info.PushName)
			}
		}
		name, muted := b.chatInfo(chat)
		b.broadcast(map[string]any{"t": "message", "jid": chat, "name": name, "group": e.Info.IsGroup, "muted": muted, "message": m})
		b.scheduleChats()
	case *events.HistorySync:
		for _, p := range e.Data.GetPushnames() {
			if j, err := types.ParseJID(p.GetID()); err == nil && p.GetPushname() != "" {
				b.db.Exec(`INSERT INTO umbra_chats (jid, name) VALUES (?, ?) ON CONFLICT(jid) DO NOTHING`, b.chatKey(j), p.GetPushname())
			}
		}
		touched := []string{}
		for _, conv := range e.Data.GetConversations() {
			jid, err := types.ParseJID(conv.GetID())
			if err != nil {
				continue
			}
			chat := b.chatKey(jid)
			touched = append(touched, chat)
			if conv.GetName() != "" {
				b.db.Exec(`INSERT INTO umbra_chats (jid, name) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET name = excluded.name`, chat, conv.GetName())
			}
			if e.Data.GetSyncType() != waHistorySync.HistorySync_ON_DEMAND {
				b.db.Exec(`INSERT INTO umbra_chats (jid, unread, muted_until, archived) VALUES (?, ?, ?, ?) ON CONFLICT(jid) DO UPDATE SET unread = excluded.unread, muted_until = excluded.muted_until, archived = excluded.archived`,
					chat, conv.GetUnreadCount(), conv.GetMuteEndTime(), conv.GetArchived())
			}
			for _, hm := range conv.GetMessages() {
				if msg, err := b.cli.ParseWebMessage(jid, hm.GetMessage()); err == nil {
					b.store(msg)
				}
			}
		}
		b.broadcast(map[string]any{"t": "updated", "jids": touched})
		b.scheduleChats()
	case *events.MarkChatAsRead:
		if e.Action.GetRead() {
			b.db.Exec(`UPDATE umbra_chats SET unread = 0 WHERE jid = ?`, b.chatKey(e.JID))
			b.scheduleChats()
		}
	case *events.Mute:
		until := int64(0)
		if e.Action.GetMuted() {
			until = e.Action.GetMuteEndTimestamp()
			if until <= 0 {
				until = -1
			}
		}
		b.db.Exec(`INSERT INTO umbra_chats (jid, muted_until) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET muted_until = excluded.muted_until`, b.chatKey(e.JID), until)
		b.scheduleChats()
	case *events.Archive:
		b.db.Exec(`INSERT INTO umbra_chats (jid, archived) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET archived = excluded.archived`, b.chatKey(e.JID), e.Action.GetArchived())
		b.scheduleChats()
	case *events.PushName:
		b.db.Exec(`INSERT INTO umbra_chats (jid, name) VALUES (?, ?) ON CONFLICT(jid) DO NOTHING`, b.chatKey(e.JID), e.NewPushName)
	}
}

func (b *bridge) chatKey(j types.JID) string {
	j = j.ToNonAD()
	if j.Server == types.HiddenUserServer {
		if pn, err := b.cli.Store.LIDs.GetPNForLID(b.ctx, j); err == nil && !pn.IsEmpty() {
			return pn.ToNonAD().String()
		}
	}
	return j.String()
}

type content struct {
	kind, text, file string
	thumb            []byte
	dur              int
	media            *waE2E.Message
}

func unwrap(m *waE2E.Message) *waE2E.Message {
	for m != nil {
		switch {
		case m.GetEphemeralMessage().GetMessage() != nil:
			m = m.GetEphemeralMessage().GetMessage()
		case m.GetViewOnceMessage().GetMessage() != nil:
			m = m.GetViewOnceMessage().GetMessage()
		case m.GetViewOnceMessageV2().GetMessage() != nil:
			m = m.GetViewOnceMessageV2().GetMessage()
		case m.GetDocumentWithCaptionMessage().GetMessage() != nil:
			m = m.GetDocumentWithCaptionMessage().GetMessage()
		default:
			return m
		}
	}
	return nil
}

func describe(m *waE2E.Message) content {
	m = unwrap(m)
	if m == nil {
		return content{}
	}
	switch {
	case m.GetConversation() != "":
		return content{kind: "text", text: m.GetConversation()}
	case m.GetExtendedTextMessage() != nil:
		return content{kind: "text", text: m.GetExtendedTextMessage().GetText()}
	case m.GetImageMessage() != nil:
		i := m.GetImageMessage()
		return content{kind: "image", text: i.GetCaption(), thumb: i.GetJPEGThumbnail(), media: m}
	case m.GetVideoMessage() != nil:
		v := m.GetVideoMessage()
		return content{kind: "video", text: v.GetCaption(), thumb: v.GetJPEGThumbnail(), dur: int(v.GetSeconds()), media: m}
	case m.GetAudioMessage() != nil:
		return content{kind: "audio", dur: int(m.GetAudioMessage().GetSeconds()), media: m}
	case m.GetStickerMessage() != nil:
		return content{kind: "sticker", file: hex.EncodeToString(m.GetStickerMessage().GetFileSHA256()), media: m}
	case m.GetDocumentMessage() != nil:
		d := m.GetDocumentMessage()
		return content{kind: "document", text: d.GetCaption(), file: d.GetFileName(), thumb: d.GetJPEGThumbnail(), media: m}
	case m.GetContactMessage() != nil:
		return content{kind: "text", text: "[contato " + m.GetContactMessage().GetDisplayName() + "]"}
	case m.GetLocationMessage() != nil:
		return content{kind: "text", text: "[localização]"}
	case m.GetPollCreationMessage() != nil:
		return content{kind: "text", text: "[enquete] " + m.GetPollCreationMessage().GetName()}
	}
	return content{}
}

func preview(kind, text, file string) string {
	label := map[string]string{"image": "📷 Foto", "video": "🎥 Vídeo", "audio": "🎤 Áudio", "sticker": "💟 Figurinha", "document": "📄 " + file}[kind]
	switch {
	case label == "":
		return text
	case text == "":
		return label
	}
	return label + " · " + text
}

func (b *bridge) store(e *events.Message) (Msg, bool) {
	c := describe(e.Message)
	if c.kind == "" || e.Info.Chat.Server == types.BroadcastServer || e.Info.Chat.Server == types.NewsletterServer {
		return Msg{}, false
	}
	chat := b.chatKey(e.Info.Chat)
	m := Msg{ID: e.Info.ID, FromMe: e.Info.IsFromMe, Text: c.text, Time: e.Info.Timestamp.Unix(), Kind: c.kind, File: c.file, Dur: c.dur}
	if e.Info.IsGroup && !e.Info.IsFromMe {
		m.Sender = e.Info.PushName
		if m.Sender == "" {
			m.Sender = b.contactName(e.Info.Sender)
		}
	}
	if len(c.thumb) > 0 {
		m.Thumb = filepath.Join(b.mediaDir, safe(m.ID)+"-thumb.jpg")
		os.WriteFile(m.Thumb, c.thumb, 0o600)
	}
	var media []byte
	if c.media != nil {
		media, _ = proto.Marshal(c.media)
	}
	_, err := b.db.Exec(`INSERT OR IGNORE INTO umbra_msgs (chat, id, from_me, sender, text, ts, kind, thumb, file, dur, media) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		chat, m.ID, m.FromMe, m.Sender, m.Text, m.Time, m.Kind, m.Thumb, m.File, m.Dur, media)
	m.Path = b.cached(m.ID)
	return m, err == nil
}

func safe(id string) string {
	return strings.Map(func(r rune) rune {
		if r == '/' || r == '.' {
			return '_'
		}
		return r
	}, id)
}

func (b *bridge) cached(id string) string {
	matches, _ := filepath.Glob(filepath.Join(b.mediaDir, safe(id)+".*"))
	for _, p := range matches {
		if !strings.HasSuffix(p, "-thumb.jpg") {
			return p
		}
	}
	return ""
}

func (b *bridge) download(chat, id string) (string, error) {
	if p := b.cached(id); p != "" {
		return p, nil
	}
	var raw []byte
	if err := b.db.QueryRow(`SELECT media FROM umbra_msgs WHERE chat = ? AND id = ?`, chat, id).Scan(&raw); err != nil || raw == nil {
		return "", fmt.Errorf("sem mídia")
	}
	msg := &waE2E.Message{}
	if err := proto.Unmarshal(raw, msg); err != nil {
		return "", err
	}
	data, err := b.cli.DownloadAny(b.ctx, msg)
	if err != nil {
		return "", err
	}
	ext := ".bin"
	mimetype := ""
	switch {
	case msg.GetImageMessage() != nil:
		mimetype = msg.GetImageMessage().GetMimetype()
	case msg.GetVideoMessage() != nil:
		mimetype = msg.GetVideoMessage().GetMimetype()
	case msg.GetAudioMessage() != nil:
		mimetype, ext = msg.GetAudioMessage().GetMimetype(), ".ogg"
	case msg.GetStickerMessage() != nil:
		mimetype, ext = msg.GetStickerMessage().GetMimetype(), ".webp"
	case msg.GetDocumentMessage() != nil:
		if e := filepath.Ext(msg.GetDocumentMessage().GetFileName()); e != "" {
			ext = e
		}
	}
	if exts, _ := mime.ExtensionsByType(strings.Split(mimetype, ";")[0]); len(exts) > 0 && ext == ".bin" {
		ext = exts[len(exts)-1]
	}
	path := filepath.Join(b.mediaDir, safe(id)+ext)
	return path, os.WriteFile(path, data, 0o600)
}

func (b *bridge) contactName(j types.JID) string {
	j = j.ToNonAD()
	if j.Server == types.HiddenUserServer {
		if pn, err := b.cli.Store.LIDs.GetPNForLID(b.ctx, j); err == nil && !pn.IsEmpty() {
			j = pn
		}
	}
	if c, err := b.cli.Store.Contacts.GetContact(b.ctx, j); err == nil && c.Found {
		for _, n := range []string{c.FullName, c.FirstName, c.PushName, c.BusinessName} {
			if n != "" {
				return n
			}
		}
	}
	return "+" + j.User
}

func (b *bridge) chatInfo(chat string) (string, bool) {
	var name string
	var until int64
	b.db.QueryRow(`SELECT COALESCE(name, ''), COALESCE(muted_until, 0) FROM umbra_chats WHERE jid = ?`, chat).Scan(&name, &until)
	j, _ := types.ParseJID(chat)
	if contact := b.contactName(j); j.Server != types.GroupServer && !strings.HasPrefix(contact, "+") || name == "" {
		name = contact
	}
	return name, until < 0 || until > time.Now().Unix()
}

func (b *bridge) syncNames() {
	if groups, err := b.cli.GetJoinedGroups(b.ctx); err == nil {
		for _, g := range groups {
			b.db.Exec(`INSERT INTO umbra_chats (jid, name) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET name = excluded.name`, g.JID.String(), g.Name)
		}
	}
	b.scheduleChats()
}

func (b *bridge) scheduleChats() {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.refresh != nil {
		b.refresh.Stop()
	}
	b.refresh = time.AfterFunc(400*time.Millisecond, func() { b.broadcast(b.chats()) })
}

func (b *bridge) chats() map[string]any {
	rows, err := b.db.Query(`
		SELECT m.chat, m.text, m.kind, m.file, m.from_me, m.ts, COALESCE(c.unread, 0), COALESCE(c.archived, 0)
		FROM umbra_msgs m
		JOIN (SELECT chat, MAX(ts) AS ts FROM umbra_msgs GROUP BY chat) last ON last.chat = m.chat AND last.ts = m.ts
		LEFT JOIN umbra_chats c ON c.jid = m.chat
		GROUP BY m.chat ORDER BY m.ts DESC LIMIT 400`)
	list := []Chat{}
	if err == nil {
		type row struct {
			c          Chat
			kind, file string
		}
		var all []row
		for rows.Next() {
			var r row
			rows.Scan(&r.c.JID, &r.c.Last, &r.kind, &r.file, &r.c.LastMe, &r.c.Time, &r.c.Unread, &r.c.Archived)
			all = append(all, r)
		}
		rows.Close()
		for _, r := range all {
			j, _ := types.ParseJID(r.c.JID)
			r.c.Group = j.Server == types.GroupServer
			r.c.Name, r.c.Muted = b.chatInfo(r.c.JID)
			r.c.Last = preview(r.kind, r.c.Last, r.file)
			list = append(list, r.c)
		}
	}
	return map[string]any{"t": "chats", "chats": list}
}

func (b *bridge) messages(chat string, limit int) map[string]any {
	rows, err := b.db.Query(`SELECT id, from_me, sender, text, ts, kind, thumb, file, dur FROM
		(SELECT * FROM umbra_msgs WHERE chat = ? ORDER BY ts DESC LIMIT ?) ORDER BY ts`, chat, limit)
	list := []Msg{}
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var m Msg
			rows.Scan(&m.ID, &m.FromMe, &m.Sender, &m.Text, &m.Time, &m.Kind, &m.Thumb, &m.File, &m.Dur)
			if m.Kind != "text" {
				m.Path = b.cached(m.ID)
			}
			list = append(list, m)
		}
	}
	return map[string]any{"t": "messages", "jid": chat, "messages": list}
}

func (b *bridge) older(chat string) {
	var id string
	var fromMe bool
	var ts int64
	if err := b.db.QueryRow(`SELECT id, from_me, ts FROM umbra_msgs WHERE chat = ? ORDER BY ts LIMIT 1`, chat).Scan(&id, &fromMe, &ts); err != nil {
		return
	}
	jid, err := types.ParseJID(chat)
	if err != nil {
		return
	}
	info := &types.MessageInfo{MessageSource: types.MessageSource{Chat: jid, IsFromMe: fromMe}, ID: id, Timestamp: time.Unix(ts, 0)}
	b.cli.SendPeerMessage(b.ctx, b.cli.BuildHistorySyncRequest(info, 50))
}

func (b *bridge) markRead(chat string) {
	var unread int
	b.db.QueryRow(`SELECT COALESCE(unread, 0) FROM umbra_chats WHERE jid = ?`, chat).Scan(&unread)
	b.db.Exec(`UPDATE umbra_chats SET unread = 0 WHERE jid = ?`, chat)
	if unread == 0 || !b.cli.IsConnected() {
		return
	}
	jid, err := types.ParseJID(chat)
	if err != nil || jid.Server == types.GroupServer {
		return
	}
	rows, err := b.db.Query(`SELECT id, ts FROM umbra_msgs WHERE chat = ? AND from_me = 0 ORDER BY ts DESC LIMIT ?`, chat, min(unread, 30))
	if err != nil {
		return
	}
	defer rows.Close()
	var ids []types.MessageID
	var last int64
	for rows.Next() {
		var id string
		var ts int64
		rows.Scan(&id, &ts)
		ids = append(ids, id)
		last = max(last, ts)
	}
	if len(ids) > 0 {
		b.cli.MarkRead(b.ctx, ids, time.Unix(last, 0), jid, types.EmptyJID)
	}
}

func (b *bridge) send(chat, text string) error {
	jid, err := types.ParseJID(chat)
	if err != nil {
		return err
	}
	resp, err := b.cli.SendMessage(b.ctx, jid, &waE2E.Message{Conversation: proto.String(text)})
	if err != nil {
		return err
	}
	m := Msg{ID: resp.ID, FromMe: true, Text: text, Time: resp.Timestamp.Unix(), Kind: "text"}
	b.db.Exec(`INSERT OR IGNORE INTO umbra_msgs (chat, id, from_me, sender, text, ts) VALUES (?, ?, 1, '', ?, ?)`, chat, m.ID, text, m.Time)
	b.broadcast(map[string]any{"t": "message", "jid": chat, "message": m})
	b.scheduleChats()
	return nil
}

func (b *bridge) serve(ln net.Listener) {
	for {
		conn, err := ln.Accept()
		if err != nil {
			return
		}
		b.mu.Lock()
		b.conns[conn] = &sync.Mutex{}
		state := b.state
		b.mu.Unlock()
		b.write(conn, state)
		b.write(conn, b.chats())
		go b.handle(conn)
	}
}

func (b *bridge) handle(conn net.Conn) {
	defer func() {
		b.mu.Lock()
		delete(b.conns, conn)
		b.mu.Unlock()
		conn.Close()
	}()
	sc := bufio.NewScanner(conn)
	sc.Buffer(make([]byte, 64*1024), 1<<20)
	for sc.Scan() {
		var req struct {
			T, JID, ID, Text, Src string
			Limit                 int
			Read                  bool
		}
		if json.Unmarshal(sc.Bytes(), &req) != nil {
			continue
		}
		switch req.T {
		case "chats":
			b.write(conn, b.chats())
		case "open":
			limit := max(req.Limit, 60)
			res := b.messages(req.JID, limit)
			b.write(conn, res)
			if req.Read {
				b.markRead(req.JID)
				b.scheduleChats()
			}
			if n := len(res["messages"].([]Msg)); n < limit && req.Limit > 60 {
				go b.older(req.JID)
			}
		case "media":
			go func(chat, id string) {
				path, err := b.download(chat, id)
				ev := map[string]any{"t": "media", "jid": chat, "id": id, "path": path}
				if err != nil {
					ev["error"] = err.Error()
				}
				b.write(conn, ev)
			}(req.JID, req.ID)
		case "avatar":
			b.avatars <- avatarReq{req.JID, conn}
		case "stickers":
			b.write(conn, b.stickers())
		case "sendSticker":
			go func(chat, src, id string) {
				if err := b.sendSticker(chat, src, id); err != nil {
					b.write(conn, map[string]any{"t": "error", "error": err.Error()})
				}
			}(req.JID, req.Src, req.ID)
		case "send":
			if text := strings.TrimSpace(req.Text); text != "" {
				if err := b.send(req.JID, text); err != nil {
					b.write(conn, map[string]any{"t": "error", "error": err.Error()})
				}
			}
		case "relink":
			b.cli.Logout(b.ctx)
			go b.relink()
		}
	}
}

func (b *bridge) write(conn net.Conn, v any) {
	data, _ := json.Marshal(v)
	b.mu.Lock()
	lock := b.conns[conn]
	b.mu.Unlock()
	if lock == nil {
		return
	}
	lock.Lock()
	defer lock.Unlock()
	conn.SetWriteDeadline(time.Now().Add(2 * time.Second))
	conn.Write(append(data, '\n'))
}

func (b *bridge) broadcast(v any) {
	b.mu.Lock()
	conns := make([]net.Conn, 0, len(b.conns))
	for c := range b.conns {
		conns = append(conns, c)
	}
	b.mu.Unlock()
	for _, c := range conns {
		b.write(c, v)
	}
}

type avatarReq struct {
	jid  string
	conn net.Conn
}

func (b *bridge) avatarWorker() {
	for r := range b.avatars {
		base := filepath.Join(b.mediaDir, "avatar-"+safe(r.jid))
		path := ""
		if st, err := os.Stat(base + ".jpg"); err == nil && time.Since(st.ModTime()) < 72*time.Hour {
			path = base + ".jpg"
		} else if st, err := os.Stat(base + ".none"); err == nil && time.Since(st.ModTime()) < 72*time.Hour {
		} else if b.cli.IsConnected() {
			path = b.fetchAvatar(r.jid, base)
			time.Sleep(150 * time.Millisecond)
		}
		b.write(r.conn, map[string]any{"t": "avatar", "jid": r.jid, "path": path})
	}
}

func (b *bridge) fetchAvatar(chat, base string) string {
	jid, err := types.ParseJID(chat)
	if err != nil {
		return ""
	}
	info, err := b.cli.GetProfilePictureInfo(b.ctx, jid, &whatsmeow.GetProfilePictureParams{Preview: true})
	if err != nil || info == nil || info.URL == "" {
		os.WriteFile(base+".none", nil, 0o600)
		return ""
	}
	resp, err := http.Get(info.URL)
	if err != nil {
		return ""
	}
	defer resp.Body.Close()
	data, err := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	if err != nil || resp.StatusCode != 200 || os.WriteFile(base+".jpg", data, 0o600) != nil {
		return ""
	}
	return base + ".jpg"
}

func (b *bridge) stickers() map[string]any {
	rows, err := b.db.Query(`SELECT chat, id, file, media FROM umbra_msgs WHERE kind = 'sticker' AND media IS NOT NULL ORDER BY ts DESC LIMIT 400`)
	list := []map[string]string{}
	if err == nil {
		defer rows.Close()
		seen := map[string]bool{}
		for rows.Next() && len(list) < 60 {
			var chat, id, sha string
			var raw []byte
			rows.Scan(&chat, &id, &sha, &raw)
			if sha == "" {
				msg := &waE2E.Message{}
				if proto.Unmarshal(raw, msg) == nil {
					sha = hex.EncodeToString(msg.GetStickerMessage().GetFileSHA256())
				}
			}
			if seen[sha] {
				continue
			}
			seen[sha] = true
			list = append(list, map[string]string{"chat": chat, "id": id, "path": b.cached(id)})
		}
	}
	return map[string]any{"t": "stickers", "stickers": list}
}

func (b *bridge) sendSticker(chat, srcChat, srcID string) error {
	jid, err := types.ParseJID(chat)
	if err != nil {
		return err
	}
	path, err := b.download(srcChat, srcID)
	if err != nil {
		return err
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	var raw []byte
	b.db.QueryRow(`SELECT media FROM umbra_msgs WHERE chat = ? AND id = ?`, srcChat, srcID).Scan(&raw)
	orig := &waE2E.Message{}
	proto.Unmarshal(raw, orig)
	o := orig.GetStickerMessage()

	up, err := b.cli.Upload(b.ctx, data, whatsmeow.MediaImage)
	if err != nil {
		return err
	}
	msg := &waE2E.Message{StickerMessage: &waE2E.StickerMessage{
		URL: proto.String(up.URL), DirectPath: proto.String(up.DirectPath), MediaKey: up.MediaKey,
		FileEncSHA256: up.FileEncSHA256, FileSHA256: up.FileSHA256, FileLength: proto.Uint64(up.FileLength),
		Mimetype: proto.String("image/webp"), Width: proto.Uint32(o.GetWidth()), Height: proto.Uint32(o.GetHeight()),
		IsAnimated: proto.Bool(o.GetIsAnimated()),
	}}
	resp, err := b.cli.SendMessage(b.ctx, jid, msg)
	if err != nil {
		return err
	}
	media, _ := proto.Marshal(msg)
	copyPath := filepath.Join(b.mediaDir, safe(resp.ID)+".webp")
	os.WriteFile(copyPath, data, 0o600)
	m := Msg{ID: resp.ID, FromMe: true, Time: resp.Timestamp.Unix(), Kind: "sticker", File: hex.EncodeToString(up.FileSHA256), Path: copyPath}
	b.db.Exec(`INSERT OR IGNORE INTO umbra_msgs (chat, id, from_me, sender, text, ts, kind, file, media) VALUES (?, ?, 1, '', '', ?, 'sticker', ?, ?)`, chat, m.ID, m.Time, m.File, media)
	b.broadcast(map[string]any{"t": "message", "jid": chat, "message": m})
	b.scheduleChats()
	return nil
}

func (b *bridge) syncChatSettings() {
	marker := filepath.Join(os.Getenv("HOME"), ".local/state/umbra/wa/appstate-v1")
	if _, err := os.Stat(marker); err == nil {
		return
	}
	for _, name := range []appstate.WAPatchName{appstate.WAPatchRegularLow, appstate.WAPatchRegularHigh} {
		if err := b.cli.FetchAppState(b.ctx, name, true, false); err != nil {
			return
		}
	}
	os.WriteFile(marker, nil, 0o600)
	b.scheduleChats()
}
