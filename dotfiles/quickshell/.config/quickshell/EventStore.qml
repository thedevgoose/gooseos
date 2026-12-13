// Calendar events / reminders. One shared instance lives in shell.qml.
// Stored as JSON in ~/.local/share/gooseos/events.json:
//   { "events": [ { id, date: "YYYY-MM-DD", time: "HH:MM" | "", title, notes,
//                   notified, dismissed, snoozeUntil } ] }
// Alert state lives in the file too, so a reminder that's showing or snoozed survives a
// reboot: notified = it has fired, dismissed = you closed it, snoozeUntil = epoch ms.
// ReminderPopup shows every fired, undismissed, unsnoozed event (see `alerts`).
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: store

    readonly property string dir: Quickshell.env("HOME") + "/.local/share/gooseos"
    readonly property var events: adapter.events

    // ---- date helpers (local time) ----
    function key(y, m, d) { return y + "-" + Theme.pad2(m + 1) + "-" + Theme.pad2(d) }

    // "09:30" -> "9:30 AM" (or "09:30" in zulu/24h mode); "" -> "ALL DAY"
    function fmtTime(t) {
        if (!t) return "ALL DAY"
        if (Theme.zulu) return t
        const [h, m] = t.split(":").map(Number)
        return (h % 12 === 0 ? 12 : h % 12) + ":" + Theme.pad2(m) + (h < 12 ? " AM" : " PM")
    }

    // Lenient time parser. Returns "HH:MM", "" for blank (all day), or null if invalid.
    // Accepts: 9, 930, 9:30, 9.30, 9pm, 9:30 p, 21:30, noon, midnight
    function parseTime(s) {
        s = (s || "").trim().toLowerCase().replace(/\s+/g, "")
        if (s === "") return ""
        if (s === "noon") return "12:00"
        if (s === "midnight") return "00:00"
        const m = s.match(/^(\d{1,2})(?:[:.]?(\d{2}))?(a|p|am|pm)?$/)
        if (!m) return null
        let h = parseInt(m[1]); const min = m[2] ? parseInt(m[2]) : 0
        if (min > 59) return null
        if (m[3]) {
            if (h < 1 || h > 12) return null
            if (m[3][0] === "p" && h !== 12) h += 12
            if (m[3][0] === "a" && h === 12) h = 0
        } else if (h > 23) return null
        return Theme.pad2(h) + ":" + Theme.pad2(min)
    }

    function eventsOn(k) {
        return events.filter(e => e.date === k)
            .sort((a, b) => (a.time || "").localeCompare(b.time || "") || a.title.localeCompare(b.title))
    }
    // set of date keys that have something on them, for the grid markers
    readonly property var busyDays: {
        const s = {}
        for (const e of events) s[e.date] = true
        return s
    }

    function dueAt(e) {
        if (!e.time) return null
        const [y, mo, d] = e.date.split("-").map(Number)
        const [h, mi] = e.time.split(":").map(Number)
        return new Date(y, mo - 1, d, h, mi)
    }

    // ---- mutations (always assign a new array so the file gets rewritten) ----
    function save(ev) {
        const due = dueAt(ev)
        const rec = {
            id: ev.id || (Date.now().toString(36) + Math.random().toString(36).slice(2, 6)),
            date: ev.date, time: ev.time || "", title: ev.title, notes: ev.notes || "",
            notified: false, dismissed: false, snoozeUntil: 0
        }
        // saving something already in the past shouldn't pop an alert for it
        if (due && due <= new Date()) { rec.notified = true; rec.dismissed = true }
        const rest = events.filter(e => e.id !== rec.id)
        adapter.events = rest.concat([rec])
    }
    function remove(id) { adapter.events = events.filter(e => e.id !== id) }
    function patch(id, fields) {
        adapter.events = events.map(e => e.id === id ? Object.assign({}, e, fields) : e)
    }
    function dismiss(id) { patch(id, { dismissed: true }) }
    function snooze(id, minutes) { patch(id, { snoozeUntil: Date.now() + minutes * 60000 }) }

    // fired and not yet dismissed (older files lack `dismissed`: treat those as done)
    readonly property var alerts: events.filter(e => e.notified && e.dismissed === false)

    // ---- storage ----
    Process {
        running: true
        command: ["mkdir", "-p", store.dir]
        onExited: file.path = store.dir + "/events.json"
    }
    FileView {
        id: file
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter() }
        JsonAdapter {
            id: adapter
            property var events: []
        }
    }

    // ---- reminders ----
    // Fire anything that has come due. Something missed by more than a day (machine off
    // for a long time) is marked done quietly; anything newer still pops when you boot.
    Timer {
        interval: 15000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const now = new Date()
            let changed = false
            const next = store.events.map(e => {
                const due = store.dueAt(e)
                if (!due || e.notified || due > now) return e
                changed = true
                const stale = now - due > 24 * 3600 * 1000
                return Object.assign({}, e, { notified: true, dismissed: stale, snoozeUntil: 0 })
            })
            if (changed) adapter.events = next
        }
    }
}
