import { createServer as createHttpServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const SERVICE_NAME = 'vskills-webapp';
export const DEFAULT_STEP_TIMEOUT_MS = 30 * 60 * 1000;
export const MAX_BODY_BYTES = 10 * 1024 * 1024;
const PUBLIC_DIR = path.join(path.dirname(fileURLToPath(import.meta.url)), 'public');

function sendJson(res, status, body) {
  res.writeHead(status, { 'content-type': 'application/json' });
  res.end(JSON.stringify(body));
}

async function readJsonBody(req) {
  const chunks = [];
  let size = 0;
  // keep draining past the limit: leaving the loop early destroys the socket before the 413 is sent
  for await (const chunk of req) {
    size += chunk.length;
    if (size <= MAX_BODY_BYTES) chunks.push(chunk);
  }
  if (size > MAX_BODY_BYTES) throw Object.assign(new Error('request body too large'), { status: 413 });
  return JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}');
}

const CONTENT_TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css' };

const FIELD_TYPES = ['select', 'text', 'diff-review-list'];
const RENDER_HINTS = ['plain', 'swatch', 'font-sample'];
const CSS_COLOR_RE = /^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$|^(rgb|rgba|hsl|hsla)\(/i;

function isNonEmptyString(value) {
  return typeof value === 'string' && value.length > 0;
}

function validateSelectField(field, prefix, errors) {
  if (!Array.isArray(field.options) || field.options.length === 0) {
    errors.push(`${prefix}.options must be a non-empty array`);
    return;
  }
  field.options.forEach((option, i) => {
    const p = `${prefix}.options[${i}]`;
    if (!isNonEmptyString(option?.label)) errors.push(`${p}.label must be a non-empty string`);
    if (!isNonEmptyString(option?.value)) errors.push(`${p}.value must be a non-empty string`);
    if (option?.renderHint !== undefined && !RENDER_HINTS.includes(option.renderHint)) {
      errors.push(`${p}.renderHint must be one of ${RENDER_HINTS.join('/')}, got "${option.renderHint}"`);
    }
    if (option?.renderHint === 'swatch' && isNonEmptyString(option.value) && !CSS_COLOR_RE.test(option.value)) {
      errors.push(`${p}.value must be a real CSS color (hex/rgb/hsl) when renderHint is "swatch", got "${option.value}"`);
    }
  });
}

function validateDiffReviewListField(field, prefix, errors) {
  if (!Array.isArray(field.items) || field.items.length === 0) {
    errors.push(`${prefix}.items must be a non-empty array`);
    return;
  }
  field.items.forEach((item, i) => {
    const p = `${prefix}.items[${i}]`;
    if (!isNonEmptyString(item?.id)) errors.push(`${p}.id must be a non-empty string`);
    if (typeof item?.before !== 'string') errors.push(`${p}.before must be a string`);
    if (typeof item?.after !== 'string') errors.push(`${p}.after must be a string`);
    if (!Array.isArray(item?.actions) || item.actions.length === 0) errors.push(`${p}.actions must be a non-empty array`);
  });
}

function validateTemplate(template) {
  const errors = [];
  if (typeof template !== 'object' || template === null) {
    return ['template must be an object'];
  }
  if (!isNonEmptyString(template.title)) errors.push('title must be a non-empty string');
  if (!Array.isArray(template.fields) || template.fields.length === 0) {
    errors.push('fields must be a non-empty array');
    return errors;
  }

  const seenIds = new Set();
  template.fields.forEach((field, i) => {
    const prefix = `fields[${i}]`;
    if (!isNonEmptyString(field?.id)) {
      errors.push(`${prefix}.id must be a non-empty string`);
    } else if (seenIds.has(field.id)) {
      errors.push(`${prefix}.id "${field.id}" duplicates another field`);
    } else {
      seenIds.add(field.id);
    }
    if (!isNonEmptyString(field?.label)) errors.push(`${prefix}.label must be a non-empty string`);
    if (!FIELD_TYPES.includes(field?.type)) {
      errors.push(`${prefix}.type must be one of ${FIELD_TYPES.join('/')}, got "${field?.type}"`);
      return;
    }
    if (field.type === 'select') validateSelectField(field, prefix, errors);
    if (field.type === 'diff-review-list') validateDiffReviewListField(field, prefix, errors);
  });

  return errors;
}

async function serveStaticFile(res, url) {
  const relativePath = url === '/' ? '/index.html' : url;
  const filePath = path.join(PUBLIC_DIR, path.normalize(relativePath));
  if (!filePath.startsWith(PUBLIC_DIR)) return false;
  try {
    const body = await readFile(filePath);
    const contentType = CONTENT_TYPES[path.extname(filePath)] || 'application/octet-stream';
    res.writeHead(200, { 'content-type': contentType });
    res.end(body);
    return true;
  } catch {
    return false;
  }
}

// The API has no auth and is on a fixed port, so any web page open in the browser can reach it.
// A foreign Host means DNS rebinding; a foreign Origin means a cross-site request. curl sends no Origin.
function isLocalRequest(req) {
  const host = req.headers.host || '';
  if (!/^(localhost|127\.0\.0\.1|\[::1\])(:\d+)?$/.test(host)) return false;
  const origin = req.headers.origin;
  return origin === undefined || origin === `http://${host}`;
}

export function createServer({ stepTimeoutMs = DEFAULT_STEP_TIMEOUT_MS } = {}) {
  let pending = null; // { id, template, resolve, timer }

  return createHttpServer(async (req, res) => {
    try {
      if (!isLocalRequest(req)) return sendJson(res, 403, { error: 'forbidden origin or host' });

      if (req.method === 'GET' && req.url === '/api/health') {
        return sendJson(res, 200, { service: SERVICE_NAME, ok: true });
      }

      if (req.method === 'GET' && req.url === '/api/current') {
        return sendJson(res, 200, pending ? { id: pending.id, ...pending.template } : null);
      }

      if (req.method === 'POST' && req.url === '/api/step') {
        if (pending) return sendJson(res, 409, { error: 'a step is already pending' });
        const template = await readJsonBody(req);
        const validationErrors = validateTemplate(template);
        if (validationErrors.length > 0) {
          return sendJson(res, 400, { error: 'invalid template', details: validationErrors });
        }
        const id = crypto.randomUUID();
        const result = await new Promise((resolve) => {
          const timer = setTimeout(() => {
            pending = null;
            resolve({ timedOut: true });
          }, stepTimeoutMs);
          pending = { id, template, resolve, timer };
        });
        if (result.timedOut) return sendJson(res, 504, { error: 'timed out waiting for answer' });
        return sendJson(res, 200, result.answer);
      }

      if (req.method === 'POST' && req.url === '/api/answer') {
        if (!pending) return sendJson(res, 404, { error: 'no step is pending' });
        // the id comes from /api/current, so an answer can only come from someone who has seen this step
        if (req.headers['x-step-id'] !== pending.id) return sendJson(res, 403, { error: 'wrong or missing step id' });
        const answer = await readJsonBody(req);
        clearTimeout(pending.timer);
        pending.resolve({ answer });
        pending = null;
        return sendJson(res, 200, { ok: true });
      }

      if (req.method === 'GET') {
        const served = await serveStaticFile(res, req.url);
        if (served) return;
      }

      res.writeHead(404, { 'content-type': 'text/plain' });
      res.end('not found');
    } catch (err) {
      sendJson(res, err.status ?? 400, { error: err.message });
    }
  });
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const port = Number(process.env.VSKILLS_WEBAPP_PORT || 4270);
  const stepTimeoutMs = Number(process.env.VSKILLS_WEBAPP_STEP_TIMEOUT_MS || DEFAULT_STEP_TIMEOUT_MS);
  // Loopback only: the API has no auth, so it must not be reachable from the LAN.
  createServer({ stepTimeoutMs }).listen(port, 'localhost', () => {
    console.log(`listening on localhost:${port}`);
  });
}
