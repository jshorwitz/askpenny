#!/usr/bin/env node
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { buildQuickenAuthorizeFlow } from '../../quicken-mcp/index.mjs';

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.zip': 'application/zip',
};

const port = Number.parseInt(process.env.PORT || '8420', 10);
const host = '127.0.0.1';
const noOpen = process.argv.includes('--no-open');
const webRoot = path.resolve(import.meta.dirname, '../../../apps/web');
const localVaultDir = path.join(os.homedir(), '.askpenny');
const localStateFile = path.join(localVaultDir, 'local-state.json');

fs.mkdirSync(localVaultDir, { recursive: true, mode: 0o700 });

let pendingQuickenFlow = null;

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', `http://${host}:${port}`);
  const method = (req.method || 'GET').toUpperCase();

  if (method === 'GET' && url.pathname === '/api/health') {
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({ ok: true, service: 'askpenny-local', bind: `${host}:${port}` }));
    return;
  }

  if (method === 'GET' && url.pathname === '/api/local-state') {
    const data = fs.existsSync(localStateFile) ? fs.readFileSync(localStateFile, 'utf8') : '{}';
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(data);
    return;
  }

  if (method === 'POST' && url.pathname === '/api/local-state') {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      const body = Buffer.concat(chunks).toString('utf8');
      fs.writeFileSync(localStateFile, body, { mode: 0o600 });
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ ok: true }));
    });
    return;
  }

  if (method === 'POST' && url.pathname === '/api/quicken-mcp/oauth-start') {
    try {
      const redirectUri = `http://${host}:${port}/oauth-return`;
      pendingQuickenFlow = await buildQuickenAuthorizeFlow({ redirectUri });
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ ok: true, authorizeUrl: pendingQuickenFlow.authorizeUrl }));
    } catch (err) {
      res.writeHead(502, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ error: err instanceof Error ? err.message : String(err) }));
    }
    return;
  }

  if (method === 'GET' && url.pathname === '/oauth-return') {
    res.writeHead(302, { Location: '/app.html?mcp=quicken' });
    res.end();
    return;
  }

  if (method === 'GET') {
    const rel =
      url.pathname === '/' || url.pathname === '/blueprint'
        ? 'index.html'
        : url.pathname === '/app'
          ? 'app.html'
          : url.pathname.replace(/^\/+/, '');
    const target = path.resolve(webRoot, rel);
    if (!target.startsWith(webRoot + path.sep) || !fs.existsSync(target) || fs.statSync(target).isDirectory()) {
      res.writeHead(404, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ error: 'Not found' }));
      return;
    }
    const ext = path.extname(target);
    res.writeHead(200, {
      'Content-Type': MIME[ext] || 'application/octet-stream',
      'X-Content-Type-Options': 'nosniff',
      'X-Frame-Options': 'SAMEORIGIN',
      'Referrer-Policy': 'no-referrer',
    });
    fs.createReadStream(target).pipe(res);
    return;
  }

  res.writeHead(405, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify({ error: 'Method not allowed' }));
});

server.listen(port, host, () => {
  const appUrl = `http://${host}:${port}/app.html`;
  console.log(`Penny local vault listening on http://${host}:${port} (iPhone/PWA view: ${appUrl})`);
  if (!noOpen) {
    const opener = process.platform === 'darwin' ? 'open' : process.platform === 'win32' ? 'start' : 'xdg-open';
    execFile(opener, [appUrl], () => {});
  }
});
