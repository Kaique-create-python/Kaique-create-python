// Fotografa as cenas exportadas por export.luau. Uso: node render.cjs <pasta servida> <saída> [cena...]
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const raiz = path.resolve(process.argv[2]), saida = path.resolve(process.argv[3]);
const tipos = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png' };
const servidor = http.createServer((req, res) => {
  const arquivo = path.join(raiz, decodeURIComponent(req.url.split('?')[0]));
  if (!arquivo.startsWith(raiz) || !fs.existsSync(arquivo)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'Content-Type': tipos[path.extname(arquivo)] || 'application/octet-stream' });
  fs.createReadStream(arquivo).pipe(res);
});
servidor.listen(0, '127.0.0.1', async () => {
  const porta = servidor.address().port;
  fs.mkdirSync(saida, { recursive: true });
  const nomes = process.argv.slice(4).length ? process.argv.slice(4)
    : fs.readdirSync(path.join(raiz, 'cenas')).filter(f => f.endsWith('.json') && f !== 'imagens.json').map(f => f.replace('.json', ''));
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  for (const nome of nomes) {
    const cena = JSON.parse(fs.readFileSync(path.join(raiz, 'cenas', nome + '.json')));
    const page = await browser.newPage({ viewport: { width: cena.w, height: cena.h }, deviceScaleFactor: 2 });
    page.on('pageerror', e => console.log('ERRO', nome, e.message));
    await page.goto(`http://127.0.0.1:${porta}/page.html?cena=${nome}`);
    await page.waitForFunction(() => window.__pronto === true, null, { timeout: 30000 });
    await page.screenshot({ path: path.join(saida, nome + '.png') });
    await page.close();
    console.log('ok', nome);
  }
  await browser.close();
  servidor.close();
});
