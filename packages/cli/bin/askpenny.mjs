#!/usr/bin/env node
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { execFile } from 'node:child_process';
import {
  buildQuickenAuthorizeFlow,
  exchangeQuickenAuthorizationCode,
  hydratePennyFromQuickenMcp,
} from '../../quicken-mcp/index.mjs';

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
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
      const status = err?.code === 'PARTNER_APPROVAL_PENDING' ? 200 : 502;
      res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(
        JSON.stringify({
          ok: false,
          code: err?.code || 'OAUTH_START_FAILED',
          fallbackUrl: '/simplifi.html#instant-csv',
          error: err instanceof Error ? err.message : String(err),
        })
      );
    }
    return;
  }

  if (method === 'GET' && url.pathname === '/oauth-return') {
    const code = url.searchParams.get('code');
    const state = url.searchParams.get('state');
    if (!code || !pendingQuickenFlow || (state && state !== pendingQuickenFlow.state)) {
      res.writeHead(302, { Location: '/simplifi.html?oauth=invalid_state' });
      res.end();
      return;
    }
    try {
      const tokens = await exchangeQuickenAuthorizationCode({
        tokenEndpoint: pendingQuickenFlow.tokenEndpoint,
        code,
        redirectUri: pendingQuickenFlow.redirectUri,
        clientId: pendingQuickenFlow.clientId,
        codeVerifier: pendingQuickenFlow.codeVerifier,
      });
      const mcpSnapshot = await hydratePennyFromQuickenMcp({
        accessToken: tokens.accessToken,
        mcpUrl: pendingQuickenFlow.mcpUrl,
      });
      const existing = fs.existsSync(localStateFile) ? JSON.parse(fs.readFileSync(localStateFile, 'utf8') || '{}') : {};
      existing.quickenMcp = mcpSnapshot;
      fs.writeFileSync(localStateFile, JSON.stringify(existing, null, 2), { mode: 0o600 });
      pendingQuickenFlow = null;
      res.writeHead(302, { Location: '/app.html?tab=penny&imported=quicken_mcp' });
      res.end();
    } catch {
      pendingQuickenFlow = null;
      res.writeHead(302, { Location: '/simplifi.html?oauth=exchange_error' });
      res.end();
    }
    return;
  }

  if (method === 'GET') {
    const cleanMap = {
      '/': 'index.html',
      '/blueprint': 'index.html',
      '/app': 'app.html',
      '/simplifi': 'simplifi.html',
      '/simplifi/': 'simplifi.html',
      '/welcome': 'welcome.html',
    };
    const rel = cleanMap[url.pathname] || url.pathname.replace(/^\/+/, '');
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
