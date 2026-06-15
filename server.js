const http = require('http');
const fs = require('fs');
const path = require('path');
const os = require('os');
const { WebSocketServer } = require('ws');
const crypto = require('crypto');

const PORT = 3000;
const UPLOAD_DIR = path.join(__dirname, 'uploads');
const MESSAGES_FILE = path.join(__dirname, 'messages.json');

if (!fs.existsSync(UPLOAD_DIR)) fs.mkdirSync(UPLOAD_DIR, { recursive: true });

// Load persisted messages
let messages = [];
if (fs.existsSync(MESSAGES_FILE)) {
  try { messages = JSON.parse(fs.readFileSync(MESSAGES_FILE, 'utf-8')); } catch {}
}

function saveMessages() {
  fs.writeFileSync(MESSAGES_FILE, JSON.stringify(messages.slice(-500), null, 2));
}

function getLocalIP() {
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const net of nets[name]) {
      if (net.family === 'IPv4' && !net.internal) return net.address;
    }
  }
  return '127.0.0.1';
}

// MIME types
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.pdf': 'application/pdf',
  '.zip': 'application/zip',
  '.rar': 'application/x-rar-compressed',
  '.7z': 'application/x-7z-compressed',
  '.txt': 'text/plain; charset=utf-8',
  '.md': 'text/markdown; charset=utf-8',
  '.doc': 'application/msword',
  '.docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  '.xls': 'application/vnd.ms-excel',
  '.xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  '.ppt': 'application/vnd.ms-powerpoint',
  '.pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
};

// HTTP Server
const server = http.createServer((req, res) => {
  const url = new URL(req.url, `http://${req.headers.host}`);
  const pathname = url.pathname;

  // CORS
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (req.method === 'OPTIONS') { res.writeHead(204); res.end(); return; }

  // Serve index.html
  if (pathname === '/' || pathname === '/index.html') {
    fs.readFile(path.join(__dirname, 'index.html'), (err, data) => {
      if (err) { res.writeHead(500); res.end('Error loading page'); return; }
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(data);
    });
    return;
  }

  // API: Send text
  if (pathname === '/api/text' && req.method === 'POST') {
    let body = '';
    req.on('data', c => body += c);
    req.on('end', () => {
      try {
        const { text } = JSON.parse(body);
        if (!text || !text.trim()) { res.writeHead(400); res.end(JSON.stringify({ error: 'Empty text' })); return; }
        const msg = { id: crypto.randomUUID(), type: 'text', content: text, time: Date.now() };
        messages.push(msg);
        saveMessages();
        broadcast({ event: 'new', message: msg });
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify(msg));
      } catch { res.writeHead(400); res.end(JSON.stringify({ error: 'Invalid JSON' })); }
    });
    return;
  }

  // API: Upload files
  if (pathname === '/api/upload' && req.method === 'POST') {
    const boundary = req.headers['content-type']?.split('boundary=')[1];
    if (!boundary) { res.writeHead(400); res.end('No boundary'); return; }

    const chunks = [];
    req.on('data', c => chunks.push(c));
    req.on('end', () => {
      const raw = Buffer.concat(chunks);
      const boundaryBuf = Buffer.from('--' + boundary);
      const parts = [];

      let start = 0;
      while (true) {
        const bStart = raw.indexOf(boundaryBuf, start);
        if (bStart === -1) break;
        const bEnd = raw.indexOf(boundaryBuf, bStart + boundaryBuf.length);
        if (bEnd === -1) break;

        const part = raw.slice(bStart + boundaryBuf.length + 2, bEnd - 2);
        const headerEnd = part.indexOf('\r\n\r\n');
        if (headerEnd !== -1) {
          const header = part.slice(0, headerEnd).toString();
          const data = part.slice(headerEnd + 4);
          const nameMatch = header.match(/name="([^"]+)"/);
          const fileMatch = header.match(/filename="([^"]+)"/);
          if (fileMatch && fileMatch[1]) {
            parts.push({ name: nameMatch?.[1], filename: fileMatch[1], data });
          }
        }
        start = bEnd;
      }

      const results = [];
      for (const part of parts) {
        const ext = path.extname(part.filename);
        const id = crypto.randomUUID();
        const storedName = id + ext;
        const filePath = path.join(UPLOAD_DIR, storedName);
        fs.writeFileSync(filePath, part.data);

        const msg = {
          id, type: 'file', filename: part.filename, size: part.data.length,
          storedName, time: Date.now()
        };
        messages.push(msg);
        results.push(msg);
      }
      saveMessages();
      for (const msg of results) broadcast({ event: 'new', message: msg });
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify(results));
    });
    return;
  }

  // API: Download file
  if (pathname.startsWith('/api/file/') && req.method === 'GET') {
    const id = pathname.split('/api/file/')[1];
    const msg = messages.find(m => m.id === id && m.type === 'file');
    if (!msg) { res.writeHead(404); res.end('Not found'); return; }
    const filePath = path.join(UPLOAD_DIR, msg.storedName);
    if (!fs.existsSync(filePath)) { res.writeHead(404); res.end('File deleted'); return; }
    const ext = path.extname(msg.filename);
    res.writeHead(200, {
      'Content-Type': MIME[ext] || 'application/octet-stream',
      'Content-Disposition': `attachment; filename*=UTF-8''${encodeURIComponent(msg.filename)}`,
      'Content-Length': fs.statSync(filePath).size,
    });
    fs.createReadStream(filePath).pipe(res);
    return;
  }

  // API: Preview file (inline)
  if (pathname.startsWith('/api/preview/') && req.method === 'GET') {
    const id = pathname.split('/api/preview/')[1];
    const msg = messages.find(m => m.id === id && m.type === 'file');
    if (!msg) { res.writeHead(404); res.end('Not found'); return; }
    const filePath = path.join(UPLOAD_DIR, msg.storedName);
    if (!fs.existsSync(filePath)) { res.writeHead(404); res.end('File deleted'); return; }
    const ext = path.extname(msg.filename);
    const mime = MIME[ext] || 'application/octet-stream';
    res.writeHead(200, {
      'Content-Type': mime,
      'Content-Disposition': `inline; filename*=UTF-8''${encodeURIComponent(msg.filename)}`,
      'Content-Length': fs.statSync(filePath).size,
    });
    fs.createReadStream(filePath).pipe(res);
    return;
  }

  // API: Get all messages
  if (pathname === '/api/messages' && req.method === 'GET') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(messages));
    return;
  }

  // API: Delete message
  if (pathname.startsWith('/api/delete/') && req.method === 'DELETE') {
    const id = pathname.split('/api/delete/')[1];
    const idx = messages.findIndex(m => m.id === id);
    if (idx === -1) { res.writeHead(404); res.end('Not found'); return; }
    const msg = messages[idx];
    if (msg.type === 'file') {
      const filePath = path.join(UPLOAD_DIR, msg.storedName);
      if (fs.existsSync(filePath)) fs.unlinkSync(filePath);
    }
    messages.splice(idx, 1);
    saveMessages();
    broadcast({ event: 'delete', id });
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ ok: true }));
    return;
  }

  // API: Clear all
  if (pathname === '/api/clear' && req.method === 'DELETE') {
    messages = [];
    saveMessages();
    for (const f of fs.readdirSync(UPLOAD_DIR)) fs.unlinkSync(path.join(UPLOAD_DIR, f));
    broadcast({ event: 'clear' });
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ ok: true }));
    return;
  }

  res.writeHead(404);
  res.end('Not Found');
});

// WebSocket
const wss = new WebSocketServer({ server });
function broadcast(data) {
  const msg = JSON.stringify(data);
  for (const ws of wss.clients) {
    if (ws.readyState === 1) ws.send(msg);
  }
}

const localIP = getLocalIP();
server.listen(PORT, '0.0.0.0', () => {
  console.log(`\n  ✅ 局域网传输服务已启动\n`);
  console.log(`  🌐 本机访问:   http://localhost:${PORT}`);
  console.log(`  📡 局域网访问: http://${localIP}:${PORT}\n`);
});
