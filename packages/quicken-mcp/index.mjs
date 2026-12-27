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
      authorizationEndpoint: 'https://simplifi.quicken.com/mcp-authorize',
      tokenEndpoint: 'https://services.quicken.com/oauth/token',
      registrationEndpoint: 'https://services.quicken.com/oauth/register',
    };
  }
  const meta = await metaRes.json();
  return {
    authorizationEndpoint: meta.authorization_endpoint || `${authServerOrigin}/authorize`,
    tokenEndpoint: meta.token_endpoint || `${authServerOrigin}/token`,
    registrationEndpoint: meta.registration_endpoint || `${authServerOrigin}/register`,
  };
}

export async function registerDynamicPublicClient(
  registrationEndpoint,
  redirectUri,
  clientName = 'Penny Family CFO',
  fetchImpl = fetch
) {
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
    let detail = '';
    try {
      const errJson = await res.json();
      detail = errJson.error_description || errJson.error || '';
    } catch {}
    const err = new Error(
      detail
        ? `Quicken MCP Dynamic Client Registration: ${detail}`
        : `Quicken MCP Dynamic Client Registration failed (HTTP ${res.status})`
    );
    if (/approved client/i.test(detail) || res.status === 400 || res.status === 403) {
      err.code = 'PARTNER_APPROVAL_PENDING';
    }
    throw err;
  }
  const json = await res.json();
  if (!json.client_id) {
    throw new Error('Quicken MCP registration response did not include client_id');
  }
  return String(json.client_id);
}

export async function buildQuickenAuthorizeFlow({
  redirectUri,
  clientId: explicitClientId = process.env.QUICKEN_OAUTH_CLIENT_ID || '',
  clientName = process.env.QUICKEN_OAUTH_CLIENT_NAME || 'Penny Family CFO',
  mcpUrl = DEFAULT_QUICKEN_MCP_URL,
  fetchImpl = fetch,
}) {
  const meta = await discoverQuickenOAuthMetadata(mcpUrl, fetchImpl);
  const clientId = explicitClientId
    ? String(explicitClientId).trim()
    : await registerDynamicPublicClient(meta.registrationEndpoint, redirectUri, clientName, fetchImpl);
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
    redirectUri,
    state,
    tokenEndpoint: meta.tokenEndpoint,
    mcpUrl,
  };
}

export async function exchangeQuickenAuthorizationCode({
  tokenEndpoint = 'https://services.quicken.com/oauth/token',
  code,
  redirectUri,
  clientId,
  codeVerifier,
  fetchImpl = fetch,
}) {
  const form = new URLSearchParams({
    grant_type: 'authorization_code',
    code: String(code),
    redirect_uri: String(redirectUri),
    client_id: String(clientId),
    code_verifier: String(codeVerifier),
  });
  const res = await fetchImpl(tokenEndpoint, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      Accept: 'application/json',
    },
    body: form.toString(),
  });
  if (!res.ok) {
    const body = await res.text().catch(() => '');
    throw new Error(`Quicken OAuth token exchange failed (HTTP ${res.status}): ${body.slice(0, 180)}`);
  }
  const tokens = await res.json();
  if (!tokens.access_token) {
    throw new Error('Quicken OAuth token response missing access_token');
  }
  return {
    accessToken: String(tokens.access_token),
    refreshToken: tokens.refresh_token ? String(tokens.refresh_token) : null,
    expiresIn: Number(tokens.expires_in || 3600),
    tokenType: String(tokens.token_type || 'Bearer'),
  };
}

export async function refreshQuickenAccessToken({
  tokenEndpoint = 'https://services.quicken.com/oauth/token',
  refreshToken,
  clientId,
  fetchImpl = fetch,
}) {
  const form = new URLSearchParams({
    grant_type: 'refresh_token',
    refresh_token: String(refreshToken),
    client_id: String(clientId),
  });
  const res = await fetchImpl(tokenEndpoint, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      Accept: 'application/json',
    },
    body: form.toString(),
  });
  if (!res.ok) {
    throw new Error(`Quicken OAuth token refresh failed (HTTP ${res.status})`);
  }
  return res.json();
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

async function openQuickenMcpSession({ accessToken, mcpUrl = DEFAULT_QUICKEN_MCP_URL, fetchImpl = fetch }) {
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

  return sessionHeaders;
}

export async function listQuickenMcpTools({ accessToken, mcpUrl = DEFAULT_QUICKEN_MCP_URL, fetchImpl = fetch }) {
  const sessionHeaders = await openQuickenMcpSession({ accessToken, mcpUrl, fetchImpl });
  const res = await fetchImpl(mcpUrl, {
    method: 'POST',
    headers: sessionHeaders,
    body: JSON.stringify({ jsonrpc: '2.0', id: 2, method: 'tools/list', params: {} }),
  });
  if (!res.ok) {
    throw new Error(`Quicken MCP tools/list failed (HTTP ${res.status})`);
  }
  const parsed = parseStreamableMcpResponse(await res.text(), res.headers.get('content-type') || '');
  return Array.isArray(parsed?.result?.tools) ? parsed.result.tools : [];
}

export async function callQuickenMcpTool({
  accessToken,
  toolName,
  args = {},
  mcpUrl = DEFAULT_QUICKEN_MCP_URL,
  fetchImpl = fetch,
}) {
  const sessionHeaders = await openQuickenMcpSession({ accessToken, mcpUrl, fetchImpl });
  const toolRes = await fetchImpl(mcpUrl, {
    method: 'POST',
    headers: sessionHeaders,
    body: JSON.stringify({
      jsonrpc: '2.0',
      id: 3,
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

export async function hydratePennyFromQuickenMcp({
  accessToken,
  mcpUrl = DEFAULT_QUICKEN_MCP_URL,
  fetchImpl = fetch,
}) {
  const tools = await listQuickenMcpTools({ accessToken, mcpUrl, fetchImpl });
  const toolNames = tools.map((t) => String(t.name || ''));
  const findTool = (rx) => toolNames.find((n) => rx.test(n));

  const accountsTool = findTool(/account|balance/i);
  const transactionsTool = findTool(/transaction|spending/i);
  const recurringTool = findTool(/recurring|bill|subscription/i);

  const payloads = {};
  for (const [key, tName] of [
    ['accounts', accountsTool],
    ['transactions', transactionsTool],
    ['recurring', recurringTool],
  ]) {
    if (!tName) continue;
    try {
      const resp = await callQuickenMcpTool({ accessToken, toolName: tName, args: {}, mcpUrl, fetchImpl });
      payloads[key] = resp?.result ?? null;
    } catch {}
  }

  return {
    source: 'quicken_mcp_oauth',
    importedAt: new Date().toISOString(),
    discoveredTools: toolNames,
    payloads,
  };
}
