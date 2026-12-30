// Runs inside each opencode window (see the README). It saves what that window's sessions are
// doing to small files for SessionPad.ahk, passes on its answers to permission requests, and
// switches to a session when asked. The files are like those of ClaudeHook.ahk.
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs"
import { basename, join } from "node:path"

const folder = join(process.env.LOCALAPPDATA ?? "", "ClaudePad")
const maxLength = 1000
const maxLines = 15
const decisions = { deny: "reject", allow: "once", always: "always" } // What SessionPad and opencode call each answer

export default {
  id: "claude-pad",
  setup(context) {
    const { data, client, ui } = context
    const sessions = new Map() // session ID -> { state, time, started, text }
    const requests = new Map() // request ID -> { sessionID, base, time, text, answeredAt }
    const syncedAt = new Map()

    // opencode loads the requests and messages of a session only when something asks for them
    function load(collection, id, key) {
      const value = collection.list(id)
      if (value === undefined && Date.now() - (syncedAt.get(key + id) ?? 0) > 5000) {
        syncedAt.set(key + id, Date.now())
        collection.sync(id).catch(() => {})
      }
      return value ?? []
    }

    function update() {
      switchSession()
      answerRequests()

      const openSessions = new Set()
      const openRequests = new Set()
      for (const tab of getTabs()) {
        const info = data.session.get(tab.sessionID)
        if (!info) continue
        const family = new Set([tab.sessionID, ...data.session.family(tab.sessionID)]) // With its subagents
        const pending = [...family].flatMap((id) => load(data.session.permission, id, "permission"))
        const asking = [...family].some((id) => load(data.session.form, id, "form").length > 0)

        let state = getState(tab, info)
        if (asking) state = "approval"
        // opencode reopens old tabs, so leave out those with nothing going on
        if (!tab.active && state === "idle" && !pending.length) continue

        openSessions.add(tab.sessionID)
        saveSession(tab, info, state, asking ? "has a question for you" : "")
        for (const request of pending) {
          openRequests.add(request.id)
          saveRequest(tab.sessionID, request)
        }
      }

      for (const id of sessions.keys())
        if (!openSessions.has(id)) {
          remove(sessionPath(id))
          sessions.delete(id)
        }
      for (const [id, request] of requests)
        if (!openRequests.has(id)) {
          removeRequest(request)
          requests.delete(id)
        }
    }

    function getTabs() {
      if (ui.tabs.enabled()) return ui.tabs.list()
      const route = ui.router.current()
      return route.type === "session" ? [{ sessionID: route.sessionID, active: true, busy: false }] : []
    }

    function getState(tab, info) {
      if (tab.busy || data.session.status(tab.sessionID) === "running") return "working"
      const viewed = (info.time.viewed ?? 0) >= (info.time.idle ?? 0)
      if (viewed || info.outcome === "interrupted") return "idle" // Denying a request interrupts it
      return info.outcome === "failed" ? "error" : info.outcome === "succeeded" ? "finished" : "idle"
    }

    function saveSession(tab, info, state, detail) {
      const id = tab.sessionID
      const session = sessions.get(id) ?? { started: now() }
      if (session.state !== state) Object.assign(session, { state, time: now() })
      sessions.set(id, session)
      const directory = info.location?.directory ?? ""
      save(sessionPath(id), session, {
        state,
        name: oneLine(basename(directory) || directory),
        detail,
        topic: oneLine(info.title ?? ""),
        active: tab.active ? 1 : 0,
        claude: process.pid,
        started: session.started,
        time: session.time,
      })
    }

    // --- Permission requests ---

    function saveRequest(sessionID, request) {
      let saved = requests.get(request.id)
      if (!saved) {
        saved = { sessionID: request.sessionID, base: join(folder, `${sessionID}.${process.pid}-${request.id}`), time: now() }
        requests.set(request.id, saved)
      }
      if (saved.answeredAt) {
        if (Date.now() - saved.answeredAt < 5000) return
        saved.answeredAt = 0 // The answer did not get through, so ask again
        saved.text = ""
      }
      const { detail, full, answerable } = describeRequest(request)
      save(`${saved.base}.request`, saved, {
        detail: oneLine(detail),
        full,
        always: describeAlways(request),
        hook: answerable ? process.pid : 0,
        claude: process.pid,
        time: saved.time,
      })
    }

    // full is what the user approves, so answerable is false if it does not show everything
    function describeRequest(request) {
      const { action } = request
      const resources = request.resources.join(", ")
      const tool = getTool(request)
      const input = tool?.state?.input
      const known = input !== null && typeof input === "object"
      let detail = `wants to use ${action} ${resources}`
      let full = `${action} ${resources}`
      if (action === "edit") {
        detail = `wants to change: ${resources}`
        full += "\n(Go to the session to see the change itself)"
      } else if (known && typeof input.command === "string") {
        if (action === "shell") {
          detail = `wants to run: ${input.command}`
          full = input.command
        } else full += `\n${input.command}`
        if (input.workdir) full += `\n(In ${input.workdir})`
      } else if (known) full += `\n${tool.name} ${JSON.stringify(input)}`
      const answerable =
        (known || action === "edit") && full.length <= maxLength && full.split("\n").length <= maxLines
      return { detail, full, answerable }
    }

    // What opencode would allow from now on. Empty if it has no such option, or it is too long to show.
    function describeAlways({ action, save: patterns }) {
      if (!patterns?.length) return ""
      const text = `${action}(${[...new Set(patterns)].join(", ")}) in this project`
      return text.length <= 300 ? text : ""
    }

    function getTool({ sessionID, source }) {
      if (source?.type !== "tool") return
      const message = load(data.session.message, sessionID, "message").find((item) => item.id === source.messageID)
      return message?.content?.find((part) => part.type === "tool" && part.id === source.id)
    }

    // SessionPad answers by renaming the request's file
    function answerRequests() {
      for (const [requestID, request] of requests) {
        const answer = Object.keys(decisions).find((name) => existsSync(`${request.base}.${name}`))
        if (!answer) continue
        removeRequest(request)
        if (request.answeredAt) continue
        request.answeredAt = Date.now()
        client.permission
          .reply({ sessionID: request.sessionID, requestID, decision: decisions[answer] })
          .catch(() => {}) // Shown again if it is still waiting
      }
    }

    function removeRequest(request) {
      for (const name of ["request", ...Object.keys(decisions)]) remove(`${request.base}.${name}`)
    }

    // --- Going to a session ---

    function switchSession() {
      const path = join(folder, `${process.pid}.go`)
      if (!existsSync(path)) return
      const sessionID = readFileSync(path, "utf8").trim()
      if (!ui.tabs.enabled() || !ui.tabs.focus(sessionID)) ui.router.navigate({ type: "session", sessionID })
      remove(path) // Tells SessionPad that it is done
    }

    function cleanUp() {
      clearInterval(timer)
      for (const id of sessions.keys()) remove(sessionPath(id))
      for (const request of requests.values()) removeRequest(request)
    }

    mkdirSync(folder, { recursive: true })
    const timer = setInterval(() => {
      try {
        update()
      } catch {} // Never disturb opencode; try again next time
    }, 300)
    return cleanUp
  },
}

function sessionPath(id) {
  return join(folder, `${id}.${process.pid}.opencode`)
}

// Writes name=value lines, only when they have changed. SessionPad may have marked a session as viewed.
function save(path, saved, fields) {
  const text = Object.entries(fields)
    .map(([name, value]) => `${name}=${String(value).replaceAll("\r", "").replaceAll("\n", "\x01")}\n`)
    .join("")
  if (text === saved.text) return
  // Write it elsewhere first, so SessionPad never reads half a file
  writeFileSync(`${path}.tmp`, text)
  renameSync(`${path}.tmp`, path)
  saved.text = text
}

function remove(path) {
  rmSync(path, { force: true })
}

function oneLine(text) {
  return text.replace(/\s+/g, " ").trim().slice(0, 200)
}

// The same format as A_NowUTC
function now() {
  return new Date().toISOString().replace(/\D/g, "").slice(0, 14)
}
