package main

import (
	"bufio"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net"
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
	"go.mau.fi/whatsmeow/proto/waE2E"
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
}

type Chat struct {
	JID    string `json:"jid"`
	Name   string `json:"name"`
	Last   string `json:"last"`
	LastMe bool   `json:"lastMe"`
	Time   int64  `json:"time"`
	Unread int    `json:"unread"`
	Group  bool   `json:"group"`
}

type bridge struct {
	ctx     context.Context
	cli     *whatsmeow.Client
	db      *sql.DB
	mu      sync.Mutex
	conns   map[net.Conn]*sync.Mutex
	state   map[string]any
	qrPath  string
	refresh *time.Timer
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	stateDir := filepath.Join(os.Getenv("HOME"), ".local/state/umbra/wa")
	must(os.MkdirAll(stateDir, 0o700))
	runtime := os.Getenv("XDG_RUNTIME_DIR")
	if runtime == "" {
		runtime = stateDir
	}

	log := waLog.Stdout("wa", "WARN", false)
	dbPath := "file:" + filepath.Join(stateDir, "wa.db") + "?_foreign_keys=on&_journal_mode=WAL&_busy_timeout=5000"
	container, err := sqlstore.New(ctx, "sqlite3", dbPath, log)
	must(err)
	device, err := container.GetFirstDevice(ctx)
	must(err)
	device.Platform = "Umbra"

	db, err := sql.Open("sqlite3", dbPath)
	must(err)
	_, err = db.Exec(`
		CREATE TABLE IF NOT EXISTS umbra_messages (chat TEXT, id TEXT, from_me INT, sender TEXT, text TEXT, ts INT, PRIMARY KEY (chat, id));
		CREATE INDEX IF NOT EXISTS umbra_messages_chat_ts ON umbra_messages (chat, ts);
		CREATE TABLE IF NOT EXISTS umbra_chats (jid TEXT PRIMARY KEY, name TEXT, unread INT DEFAULT 0);`)
	must(err)

	b := &bridge{
		ctx:    ctx,
		cli:    whatsmeow.NewClient(device, log),
		db:     db,
		conns:  map[net.Conn]*sync.Mutex{},
		state:  map[string]any{"t": "state", "state": "connecting"},
		qrPath: filepath.Join(runtime, "umbra-wa-qr.png"),
	}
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
	case *events.Disconnected:
		b.setState("connecting", nil)
	case *events.LoggedOut:
		b.setState("loggedout", nil)
		b.cli.Store.Delete(b.ctx)
		go func() {
			b.cli.Disconnect()
			time.Sleep(time.Second)
			b.connect()
		}()
	case *events.Message:
		if m, ok := b.store(e); ok {
			chat := b.chatKey(e.Info.Chat)
			if !e.Info.IsFromMe {
				b.db.Exec(`INSERT INTO umbra_chats (jid, unread) VALUES (?, 1) ON CONFLICT(jid) DO UPDATE SET unread = unread + 1`, chat)
			}
			if e.Info.PushName != "" && !e.Info.IsFromMe && !e.Info.IsGroup {
				b.db.Exec(`INSERT INTO umbra_chats (jid, name) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET name = COALESCE(name, excluded.name)`, chat, e.Info.PushName)
			}
			b.broadcast(map[string]any{"t": "message", "jid": chat, "message": m})
			b.scheduleChats()
		}
	case *events.HistorySync:
		for _, conv := range e.Data.GetConversations() {
			jid, err := types.ParseJID(conv.GetID())
			if err != nil {
				continue
			}
			chat := b.chatKey(jid)
			if conv.GetName() != "" {
				b.db.Exec(`INSERT INTO umbra_chats (jid, name) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET name = excluded.name`, chat, conv.GetName())
			}
			b.db.Exec(`INSERT INTO umbra_chats (jid, unread) VALUES (?, ?) ON CONFLICT(jid) DO UPDATE SET unread = excluded.unread`, chat, conv.GetUnreadCount())
			for _, hm := range conv.GetMessages() {
				if msg, err := b.cli.ParseWebMessage(jid, hm.GetMessage()); err == nil {
					b.store(msg)
				}
			}
		}
		b.scheduleChats()
	case *events.MarkChatAsRead:
		if e.Action.GetRead() {
			b.db.Exec(`UPDATE umbra_chats SET unread = 0 WHERE jid = ?`, b.chatKey(e.JID))
			b.scheduleChats()
		}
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

func (b *bridge) store(e *events.Message) (Msg, bool) {
	text := describe(e.Message)
	if text == "" || e.Info.Chat.Server == types.BroadcastServer {
		return Msg{}, false
	}
	m := Msg{ID: e.Info.ID, FromMe: e.Info.IsFromMe, Text: text, Time: e.Info.Timestamp.Unix()}
	if e.Info.IsGroup && !e.Info.IsFromMe {
		m.Sender = e.Info.PushName
		if m.Sender == "" {
			m.Sender = b.contactName(e.Info.Sender)
		}
	}
	_, err := b.db.Exec(`INSERT OR IGNORE INTO umbra_messages (chat, id, from_me, sender, text, ts) VALUES (?, ?, ?, ?, ?, ?)`,
		b.chatKey(e.Info.Chat), m.ID, m.FromMe, m.Sender, m.Text, m.Time)
	return m, err == nil
}

func describe(m *waE2E.Message) string {
	if m == nil {
		return ""
	}
	if inner := m.GetEphemeralMessage().GetMessage(); inner != nil {
		return describe(inner)
	}
	if inner := m.GetViewOnceMessage().GetMessage(); inner != nil {
		return describe(inner)
	}
	if inner := m.GetDocumentWithCaptionMessage().GetMessage(); inner != nil {
		return describe(inner)
	}
	withCaption := func(label, caption string) string {
		if caption == "" {
			return label
		}
		return label + " " + caption
	}
	switch {
	case m.GetConversation() != "":
		return m.GetConversation()
	case m.GetExtendedTextMessage() != nil:
		return m.GetExtendedTextMessage().GetText()
	case m.GetImageMessage() != nil:
		return withCaption("[foto]", m.GetImageMessage().GetCaption())
	case m.GetVideoMessage() != nil:
		return withCaption("[vídeo]", m.GetVideoMessage().GetCaption())
	case m.GetAudioMessage() != nil:
		return "[áudio]"
	case m.GetStickerMessage() != nil:
		return "[figurinha]"
	case m.GetDocumentMessage() != nil:
		return withCaption("[arquivo "+m.GetDocumentMessage().GetFileName()+"]", m.GetDocumentMessage().GetCaption())
	case m.GetContactMessage() != nil:
		return "[contato " + m.GetContactMessage().GetDisplayName() + "]"
	case m.GetLocationMessage() != nil:
		return "[localização]"
	case m.GetPollCreationMessage() != nil:
		return "[enquete] " + m.GetPollCreationMessage().GetName()
	}
	return ""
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
	b.refresh = time.AfterFunc(300*time.Millisecond, func() { b.broadcast(b.chats()) })
}

func (b *bridge) chats() map[string]any {
	rows, err := b.db.Query(`
		SELECT m.chat, COALESCE(c.name, ''), m.text, m.from_me, m.ts, COALESCE(c.unread, 0)
		FROM umbra_messages m
		JOIN (SELECT chat, MAX(ts) AS ts FROM umbra_messages GROUP BY chat) last ON last.chat = m.chat AND last.ts = m.ts
		LEFT JOIN umbra_chats c ON c.jid = m.chat
		GROUP BY m.chat ORDER BY m.ts DESC LIMIT 80`)
	list := []Chat{}
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var c Chat
			rows.Scan(&c.JID, &c.Name, &c.Last, &c.LastMe, &c.Time, &c.Unread)
			j, _ := types.ParseJID(c.JID)
			c.Group = j.Server == types.GroupServer
			if contact := b.contactName(j); !c.Group && !strings.HasPrefix(contact, "+") || c.Name == "" {
				c.Name = contact
			}
			list = append(list, c)
		}
	}
	return map[string]any{"t": "chats", "chats": list}
}

func (b *bridge) messages(chat string) map[string]any {
	rows, err := b.db.Query(`SELECT id, from_me, sender, text, ts FROM (SELECT * FROM umbra_messages WHERE chat = ? ORDER BY ts DESC LIMIT 120) ORDER BY ts`, chat)
	list := []Msg{}
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var m Msg
			rows.Scan(&m.ID, &m.FromMe, &m.Sender, &m.Text, &m.Time)
			list = append(list, m)
		}
	}
	return map[string]any{"t": "messages", "jid": chat, "messages": list}
}

func (b *bridge) markRead(chat string) {
	var unread int
	b.db.QueryRow(`SELECT COALESCE(unread, 0) FROM umbra_chats WHERE jid = ?`, chat).Scan(&unread)
	b.db.Exec(`UPDATE umbra_chats SET unread = 0 WHERE jid = ?`, chat)
	if unread == 0 || !b.cli.IsConnected() {
		return
	}
	jid, err := types.ParseJID(chat)
	if err != nil {
		return
	}
	rows, err := b.db.Query(`SELECT id, ts FROM umbra_messages WHERE chat = ? AND from_me = 0 ORDER BY ts DESC LIMIT ?`, chat, min(unread, 30))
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
	if len(ids) > 0 && jid.Server != types.GroupServer {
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
	m := Msg{ID: resp.ID, FromMe: true, Text: text, Time: resp.Timestamp.Unix()}
	b.db.Exec(`INSERT OR IGNORE INTO umbra_messages (chat, id, from_me, sender, text, ts) VALUES (?, ?, 1, '', ?, ?)`, chat, m.ID, text, m.Time)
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
		var req struct{ T, JID, Text string }
		if json.Unmarshal(sc.Bytes(), &req) != nil {
			continue
		}
		switch req.T {
		case "chats":
			b.write(conn, b.chats())
		case "open":
			b.write(conn, b.messages(req.JID))
			b.markRead(req.JID)
			b.scheduleChats()
		case "send":
			if text := strings.TrimSpace(req.Text); text != "" {
				if err := b.send(req.JID, text); err != nil {
					b.write(conn, map[string]any{"t": "error", "error": err.Error()})
				}
			}
		case "logout":
			b.cli.Logout(b.ctx)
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
