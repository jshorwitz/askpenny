import crypto from 'node:crypto';

export const DEFAULT_QUICKEN_MCP_URL = 'https://mcp.quicken.com/api/mcp';

export function generatePkcePair() {
  const verifier = crypto.randomBytes(32).toString('base64url');
  const challenge = crypto.createHash('sha256').update(verifier).digest('base64url');
  return { verifier, challenge };
}

export async function discoverQuickenOAuthMetadata(mcpUrl = DEFAULT_QUICKEN_MCP_URL, fetchImpl = fetch) {
  const origin = new URL(mcpUrl).origin;
  let authServerOrigin = origin;

  try {
    const pr = await fetchImpl(`${origin}/.well-known/oauth-protected-resource`);
    if (pr.ok) {
      const prJson = await pr.json();
      if (Array.isArray(prJson.authorization_servers) && prJson.authorization_servers[0]) {
        authServerOrigin = String(prJson.authorization_servers[0]).replace(/\/+$/, '');
      }
    }
  } catch {
    // Fallback to MCP origin
  }

  const metaRes = await fetchImpl(`${authServerOrigin}/.well-known/oauth-authorization-server`);
  if (!metaRes.ok) {
    return {
      authorizationEndpoint: `${authServerOrigin}/authorize`,
      tokenEndpoint: `${authServerOrigin}/token`,
      registrationEndpoint: `${authServerOrigin}/register`,
    };
  }
  const meta = await metaRes.json();
  return {
    authorizationEndpoint: meta.authorization_endpoint || `${authServerOrigin}/authorize`,
    tokenEndpoint: meta.token_endpoint || `${authServerOrigin}/token`,
    registrationEndpoint: meta.registration_endpoint || `${authServerOrigin}/register`,
  };
}

export async function registerDynamicPublicClient(registrationEndpoint, redirectUri, clientName = 'Penny Local Family CFO', fetchImpl = fetch) {
  const res = await fetchImpl(registrationEndpoint, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({
      client_name: clientName,
      redirect_uris: [redirectUri],
      grant_types: ['authorization_code', 'refresh_token'],
      response_types: ['code'],
      token_endpoint_auth_method: 'none',
    }),
  });
  if (!res.ok) {
    throw new Error(`Quicken MCP Dynamic Client Registration failed (HTTP ${res.status})`);
  }
  const json = await res.json();
  if (!json.client_id) {
    throw new Error('Quicken MCP registration response did not include client_id');
  }
  return String(json.client_id);
}

export async function buildQuickenAuthorizeFlow({ redirectUri, mcpUrl = DEFAULT_QUICKEN_MCP_URL, fetchImpl = fetch }) {
  const meta = await discoverQuickenOAuthMetadata(mcpUrl, fetchImpl);
  const clientId = await registerDynamicPublicClient(meta.registrationEndpoint, redirectUri, 'Penny Local Family CFO', fetchImpl);
  const { verifier, challenge } = generatePkcePair();
  const state = crypto.randomBytes(24).toString('base64url');

  const authUrl = new URL(meta.authorizationEndpoint);
  authUrl.searchParams.set('response_type', 'code');
  authUrl.searchParams.set('client_id', clientId);
  authUrl.searchParams.set('redirect_uri', redirectUri);
  authUrl.searchParams.set('code_challenge', challenge);
  authUrl.searchParams.set('code_challenge_method', 'S256');
  authUrl.searchParams.set('state', state);

  return {
    authorizeUrl: authUrl.toString(),
    clientId,
    codeVerifier: verifier,
    state,
    tokenEndpoint: meta.tokenEndpoint,
    mcpUrl,
  };
}

function parseStreamableMcpResponse(text, contentType = '') {
  if (contentType.includes('text/event-stream') || text.startsWith('event:')) {
    const dataLines = text
      .split(/\r?\n/)
      .filter((line) => line.startsWith('data:'))
      .map((line) => line.slice(5).trim())
      .filter(Boolean);
    for (let i = dataLines.length - 1; i >= 0; i--) {
      try {
        return JSON.parse(dataLines[i]);
      } catch {}
    }
  }
  return JSON.parse(text);
}

export async function callQuickenMcpTool({ accessToken, toolName, args = {}, mcpUrl = DEFAULT_QUICKEN_MCP_URL, fetchImpl = fetch }) {
  const headers = {
    Authorization: `Bearer ${accessToken}`,
    'Content-Type': 'application/json',
    Accept: 'application/json, text/event-stream',
  };

  const initRes = await fetchImpl(mcpUrl, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      jsonrpc: '2.0',
      id: 1,
      method: 'initialize',
      params: {
        protocolVersion: '2025-03-26',
        capabilities: {},
        clientInfo: { name: 'askpenny', version: '0.1.0' },
      },
    }),
  });
  if (!initRes.ok) {
    throw new Error(`Quicken MCP initialize failed (HTTP ${initRes.status})`);
  }
  const sessionId = initRes.headers.get('Mcp-Session-Id') || initRes.headers.get('mcp-session-id');
  const sessionHeaders = sessionId ? { ...headers, 'Mcp-Session-Id': sessionId } : headers;

  await fetchImpl(mcpUrl, {
    method: 'POST',
    headers: sessionHeaders,
    body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }),
  }).catch(() => {});

  const toolRes = await fetchImpl(mcpUrl, {
    method: 'POST',
    headers: sessionHeaders,
    body: JSON.stringify({
      jsonrpc: '2.0',
      id: 2,
      method: 'tools/call',
      params: { name: toolName, arguments: args },
    }),
  });
  if (!toolRes.ok) {
    throw new Error(`Quicken MCP tool ${toolName} failed (HTTP ${toolRes.status})`);
  }
  const rawText = await toolRes.text();
  return parseStreamableMcpResponse(rawText, toolRes.headers.get('content-type') || '');
}
