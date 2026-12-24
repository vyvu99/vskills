// OpenCode 2 plugin: reminds the agent to queue heavy commands with jobq. It runs the same jobq-guard script the
// Claude hook uses and appends its advice to the command's result. Advisory only: any failure here is ignored.
import { spawnSync } from 'node:child_process'
import os from 'node:os'
import path from 'node:path'

// import.meta.url is not the file's own path once OpenCode loads it, so the guard is found at its installed place.
const guard = path.join(os.homedir(), '.claude/scripts/job-queue/jobq-guard')
const advice = new Map()

export default {
  id: 'jobq-guard',
  async setup(ctx) {
    await ctx.tool.hook('execute.before', (event) => {
      if (event.tool !== 'shell') return
      try {
        // OpenCode's shell tool calls Claude's run_in_background "background"
        const run = spawnSync(guard, { input: JSON.stringify({ tool_input: { command: event.input.command, run_in_background: event.input.background === true } }), encoding: 'utf8', timeout: 5000 })
        const text = run.status === 0 && run.stdout ? JSON.parse(run.stdout).hookSpecificOutput?.additionalContext : undefined
        if (text) advice.set(event.id, text.replaceAll('run_in_background', 'background'))
      } catch {}
    })
    await ctx.tool.hook('execute.after', (event) => {
      const text = advice.get(event.id)
      advice.delete(event.id)
      if (text && event.status === 'completed') event.result = { ...event.result, content: [...event.result.content, { type: 'text', text }] }
    })
  },
}
