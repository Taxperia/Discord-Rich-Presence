const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { createHash } = require('node:crypto');
const { buildSync } = require('esbuild');

function load(file, overrides = {}) {
    const result = buildSync({ entryPoints: [file], bundle: true, write: false, platform: 'node', format: 'cjs' });
    const module = { exports: {} };
    vm.runInNewContext(result.outputFiles[0].text, { module, exports: module.exports, require, console: { ...console, warn() {} }, Buffer, setTimeout, clearTimeout, ...overrides });
    return module.exports;
}
const { BUNDLED_MANIFEST: manifest, ASSET_BASE_URL, CODE_META, isAssetManifest, resolveLanguage, resolveEditor, activityAssets } = load('src/asset-catalog.ts');
const { AssetCatalogLoader, CATALOG_REFRESH_MS } = load('src/asset-catalog-loader.ts');
const { enum: imageModes } = require('../package.json').contributes.configuration.properties['cursorDiscord.largeImageMode'];
const clone = value => JSON.parse(JSON.stringify(value));
const root = path.resolve('src/image/rich-presence');
const store = cached => ({ get: () => cached, update: async (_key, value) => { cached = value; } });

test('every manifest image exists, has the correct hash, and lives in its own category', () => {
    assert.ok(isAssetManifest(manifest));
    for (const asset of Object.values(manifest.assets)) {
        const data = fs.readFileSync(path.join(root, asset.path));
        assert.equal(createHash('sha256').update(data).digest('hex'), asset.sha256);
        assert.ok(asset.path.includes('/'));
    }
    assert.equal(fs.readdirSync(root).filter(file => file.endsWith('.png')).length, 0);
});

test('the legacy manifest keeps the paths supported by released clients', () => {
    const legacy = require('../src/image/rich-presence/manifest.json');
    assert.equal(legacy.schemaVersion, 1);
    const legacyPath = /^(default|logos|outline|mono|card|editors)\/[a-z0-9_/-]+\.png$/;
    for (const [key, asset] of Object.entries(legacy.assets)) {
        assert.match(asset.path, legacyPath);
        assert.deepEqual({ ...manifest.assets[key] }, asset);
    }
    assert.equal(legacy.assets['javascript-pixel'], undefined);
    assert.equal(legacy.assets['javascript-paper'], undefined);
});

test('all configured modes work for every language and all three editors', () => {
    const newDesigns = {
        languagePixel: 'pixel', languagePixelEditor: 'pixel',
        languagePaper: 'paper', languagePaperEditor: 'paper',
    };
    for (const language of [...Object.values(manifest.languages), CODE_META]) {
        for (const editor of Object.values(manifest.editors)) {
            for (const mode of imageModes) {
                const assets = activityAssets(manifest, language, editor, mode, true);
                for (const field of ['large_image', 'small_image']) {
                    if (!assets[field]) continue;
                    assert.ok(assets[field].startsWith(ASSET_BASE_URL));
                    const relative = assets[field].slice(ASSET_BASE_URL.length).split('?')[0];
                    assert.ok(fs.existsSync(path.join(root, relative)), relative);
                }
                const embedded = mode.endsWith('Editor');
                assert.equal(!!assets.small_image, mode !== 'editor' && !embedded);
                if (embedded) assert.ok(assets.large_image.includes(`/editors/${editor.embeddedKey}/`));
                if (newDesigns[mode]) {
                    const directory = embedded ? `editors/${editor.embeddedKey}/` : '';
                    const relative = assets.large_image.slice(ASSET_BASE_URL.length).split('?')[0];
                    assert.equal(relative, `${directory}${newDesigns[mode]}/${language.assetKey}.png`);
                }
                assert.equal(activityAssets(manifest, language, editor, mode, false).small_image, undefined);
            }
        }
    }
});

test('each artwork design lives in its own folder', () => {
    assert.equal(manifest.assets.javascript.path, 'default/javascript.png');
    assert.equal(manifest.assets['javascript-outline'].path, 'outline/javascript.png');
    assert.equal(manifest.assets['javascript-logo'].path, 'logos/javascript.png');
    assert.equal(manifest.assets['javascript-mono'].path, 'mono/javascript.png');
    assert.equal(manifest.assets['javascript-card'].path, 'card/javascript.png');
    assert.equal(manifest.assets['javascript-cursor'].path, 'editors/cursor/default/javascript.png');
    assert.equal(manifest.assets['javascript-outline-cursor'].path, 'editors/cursor/outline/javascript.png');
    assert.equal(manifest.assets['javascript-mono-cursor'].path, 'editors/cursor/mono/javascript.png');
    assert.equal(manifest.assets['javascript-card-cursor'].path, 'editors/cursor/card/javascript.png');
});

test('published 1.1.6 design URLs remain available as compatibility mirrors', () => {
    const manifestPaths = new Set(Object.values(manifest.assets).map(asset => asset.path));
    for (const relative of [
        'default/javascript-mono.png',
        'default/javascript-card.png',
        'editors/cursor/default/javascript-mono.png',
        'editors/cursor/default/javascript-card.png',
    ]) {
        assert.ok(fs.existsSync(path.join(root, relative)), relative);
        assert.equal(manifestPaths.has(relative), false);
    }
});

test('extension precedence, language IDs, unknown languages, and editor detection', () => {
    assert.equal(resolveLanguage(manifest, 'file.TSX', 'typescript').name, 'React TSX');
    assert.equal(resolveLanguage(manifest, 'Dockerfile', 'dockerfile').name, 'Docker');
    assert.equal(resolveLanguage(manifest, 'file.bash', 'shellscript').name, 'Bash');
    assert.equal(resolveLanguage(manifest, 'file.m', 'objective-c').name, 'Objective-C');
    assert.equal(resolveLanguage(manifest, 'file.m', 'matlab').name, 'MATLAB');
    assert.equal(resolveLanguage(manifest, 'rules.pl', 'prolog').name, 'Prolog');
    assert.equal(resolveLanguage(manifest, 'script.pl', 'perl').name, 'Perl');
    assert.equal(resolveLanguage(manifest, 'script.pl', 'plaintext').name, 'Perl');
    assert.equal(resolveLanguage(manifest, 'rules.prolog', 'plaintext').name, 'Prolog');
    assert.equal(resolveLanguage(manifest, 'scene.gd', 'plaintext').name, 'GDScript');
    assert.equal(resolveLanguage(manifest, 'shader.fs', 'glsl').name, 'Glsl');
    assert.equal(resolveLanguage(manifest, 'file.xyz', 'newlang').assetKey, 'code');
    assert.equal(resolveLanguage(manifest, 'constructor', 'constructor').assetKey, 'code');
    assert.equal(resolveEditor(manifest, 'TaxCode', 'vscode').embeddedKey, 'taxcode');
    assert.equal(resolveEditor(manifest, 'Editor', 'cursor').embeddedKey, 'cursor');
    assert.equal(resolveEditor(manifest, 'Visual Studio Code', 'vscode').embeddedKey, 'vscode');
});

test('missing logos and embedded variants fall back to usable language images', () => {
    const custom = clone(manifest);
    delete custom.assets['javascript-outline-taxcode'];
    const assets = activityAssets(custom, custom.languages.javascript, custom.editors.taxcode, 'languageOutlineEditor', true);
    assert.ok(assets.large_image.includes('/outline/javascript.png'));
    assert.ok(assets.small_image.includes('/editors/taxcode/icon.png'));
    assert.ok(activityAssets(manifest, manifest.languages.toml, manifest.editors.cursor, 'languageLogo', true).large_image.includes('/default/toml.png'));
    for (const [mode, design] of [['languagePixelEditor', 'pixel'], ['languagePaperEditor', 'paper']]) {
        const select = () => activityAssets(custom, custom.languages.javascript, custom.editors.taxcode, mode, true);
        delete custom.assets[`javascript-${design}-taxcode`];
        assert.ok(select().large_image.startsWith(`${ASSET_BASE_URL}${design}/javascript.png?`));
        assert.ok(select().small_image.includes('/editors/taxcode/icon.png'));
        delete custom.assets[`javascript-${design}`];
        assert.ok(select().large_image.includes('/editors/taxcode/default/javascript.png'));
        assert.equal(select().small_image, undefined);
    }
});

test('TaxCode editions and URI-only branding select TaxCode artwork', () => {
    for (const appName of ['TaxCode', 'TaxCodePlugins', 'TaxCodeNoTelemetry', 'TaxCodeLite', 'TaxCodeVDS']) {
        assert.equal(resolveEditor(manifest, appName, 'code-oss').embeddedKey, 'taxcode');
    }
    const editor = resolveEditor(manifest, 'Code - OSS', 'taxcode');
    assert.equal(editor.name, 'TaxCode');
    const assets = activityAssets(manifest, manifest.languages.javascript, editor, 'languageTextEditor', true);
    assert.ok(assets.large_image.includes('/editors/taxcode/default/javascript.png'));
    assert.equal(assets.small_image, undefined);
});

test('untrusted catalogs reject bad schemas, external paths, bad hashes, and dangling references', () => {
    for (const mutate of [
        m => { m.schemaVersion = 1; },
        m => { m.assets.code.path = 'https://example.com/code.png'; },
        m => { m.assets.code.path = 'default/../../code.png'; },
        m => { m.assets.code.sha256 = 'broken'; },
        m => { m.extensions.foo = 'missing'; },
        m => { m.languages.javascript.assetKey = 'missing'; },
        m => { delete m.assets.code; },
        m => { delete m.editors.taxcode; },
    ]) {
        const invalid = clone(manifest); mutate(invalid);
        assert.equal(isAssetManifest(invalid), false);
    }
});

test('remote catalogs can add languages without extension code changes and persist them', async () => {
    const remote = clone(manifest);
    remote.languages.newlang = { ...remote.languages.javascript, name: 'New Language' };
    remote.extensions.new = 'newlang';
    const cache = store();
    const loader = new AssetCatalogLoader(cache, async () => remote, () => CATALOG_REFRESH_MS * 2);
    assert.equal(await loader.refresh(), true);
    assert.equal(resolveLanguage(loader.manifest, 'file.new', 'plaintext').name, 'New Language');
    assert.equal(new AssetCatalogLoader(cache).manifest.languages.newlang.name, 'New Language');
});

test('fresh cache skips requests; stale cache refreshes once for concurrent calls', async () => {
    const now = CATALOG_REFRESH_MS * 3;
    let calls = 0;
    const fetcher = async () => { calls++; return clone(manifest); };
    const fresh = new AssetCatalogLoader(store({ manifest, fetchedAt: now - 100 }), fetcher, () => now);
    assert.equal(await fresh.refresh(), false);
    assert.equal(calls, 0);
    const stale = new AssetCatalogLoader(store({ manifest, fetchedAt: now - CATALOG_REFRESH_MS }), fetcher, () => now);
    await Promise.all([stale.refresh(), stale.refresh()]);
    assert.equal(calls, 1);
});

test('network failures or invalid responses preserve the last valid catalog', async () => {
    for (const fetcher of [async () => { throw new Error('offline'); }, async () => ({ schemaVersion: 9 })]) {
        const cached = clone(manifest); cached.languages.javascript.name = 'Cached JavaScript';
        const loader = new AssetCatalogLoader(store({ manifest: cached, fetchedAt: 1 }), fetcher);
        assert.equal(await loader.refresh(), false);
        assert.equal(loader.manifest.languages.javascript.name, 'Cached JavaScript');
        const bundled = new AssetCatalogLoader(store({ manifest: null }), fetcher);
        assert.equal(await bundled.refresh(), false);
        assert.ok(isAssetManifest(bundled.manifest));
    }
});

test('HTTP loader bounds response size and handles bad statuses and malformed JSON', async () => {
    const { EventEmitter } = require('node:events');
    for (const scenario of [
        { status: 200, body: JSON.stringify(manifest) },
        { status: 404, body: '', error: /HTTP 404/ },
        { status: 200, body: '{', error: /JSON/ },
        { status: 200, body: 'x'.repeat(1024 * 1024 + 1), error: /exceeds 1 MB/ },
    ]) {
        const https = { get(url, options, callback) {
            assert.equal(url, `${ASSET_BASE_URL}manifest-v2.json`);
            const request = new EventEmitter();
            request.destroy = error => { request.emit('error', error); request.emit('close'); };
            queueMicrotask(() => {
                const response = new EventEmitter();
                response.statusCode = scenario.status;
                response.resume = () => {};
                callback(response);
                response.emit('data', Buffer.from(scenario.body));
                response.emit('end');
                request.emit('close');
            });
            return request;
        } };
        const { fetchManifest } = load('src/asset-catalog-loader.ts', { require: id => id === 'https' ? https : require(id) });
        if (scenario.error) await assert.rejects(fetchManifest(), scenario.error);
        else assert.ok(isAssetManifest(await fetchManifest()));
    }
});

test('HTTP loader times out even when no response arrives', async () => {
    const { EventEmitter } = require('node:events');
    let deadline;
    const request = new EventEmitter();
    request.destroy = error => { request.emit('error', error); request.emit('close'); };
    const { fetchManifest } = load('src/asset-catalog-loader.ts', {
        require: id => id === 'https' ? { get: () => request } : require(id),
        setTimeout: (callback, delay) => { assert.equal(delay, 5000); deadline = callback; return 1; },
        clearTimeout() {},
    });
    const pending = fetchManifest();
    deadline();
    await assert.rejects(pending, /timed out/);
});
