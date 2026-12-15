import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { thirdPartyNotices } from '../src/nifoy/npm_notices.mjs'

test('license report includes bundled packages, notices and supplemental text', () => {
  const cwd = process.cwd()
  const root = mkdtempSync(join(tmpdir(), 'nifoy-notices-'))
  try {
    const web = join(root, '.nifoy/web')
    mkdirSync(web, { recursive: true })
    process.chdir(web)
    function dependency(path, name, version, license) {
      const dir = resolve('node_modules', path)
      mkdirSync(dir, { recursive: true })
      writeFileSync(join(dir, 'package.json'), JSON.stringify({name, version, license: 'MIT'}))
      if (license) writeFileSync(join(dir, 'LICENSE.md'), license)
      return join(dir, 'index.js')
    }
    const scoped = dependency('@scope/thing', '@scope/thing', '1.2.3', 'First license')
    writeFileSync('node_modules/@scope/thing/NOTICE', 'Original attribution')
    const nested = dependency('parent/node_modules/@scope/thing', '@scope/thing', '2.0.0', 'Second license')
    const css = dependency('styles', 'styles', '1.0.0', 'Style license').replace('index.js', 'styles.css')
    const missing = dependency('missing', 'missing', '3.0.0')
    const unused = dependency('unused', 'unused', '1.0.0', 'Unused license')
    writeFileSync('.generated.json', '["src/logic.js","src/View.tsx"]')
    writeFileSync(join(root, 'THIRD_PARTY_NOTICES.txt'), 'Font attribution')
    const warnings = []
    const files = []
    const context = {
      warn: text => warnings.push(text),
      getModuleIds: () => [css, unused],
      addWatchFile: path => assert.equal(path, join(root, 'THIRD_PARTY_NOTICES.txt')),
      emitFile: file => files.push(file),
    }
    const plugin = thirdPartyNotices('Nim test notice')
    plugin.generateBundle.call(context, {}, {
      main: { type: 'chunk', moduleIds: [scoped, nested, missing, resolve('src/logic.js')] },
      lazy: { type: 'chunk', moduleIds: [scoped + '?commonjs'] },
      image: { type: 'asset' },
    })
    assert.equal(files[0].fileName, 'THIRD_PARTY_LICENSES.txt')
    const report = files[0].source
    assert.equal(report.split('@scope/thing@1.2.3').length, 2)
    assert.ok(report.indexOf('First license') < report.indexOf('Second license'))
    for (const text of ['First license', 'Second license', 'Style license', 'Original attribution',
                        'missing@3.0.0', 'Font attribution', 'Nim test notice']) {
      assert.ok(report.includes(text), text)
    }
    assert.ok(!report.includes('Unused license'))
    assert.ok(!report.includes(root))
    assert.equal(warnings.length, 1)
    assert.match(warnings[0], /missing@3.0.0/)
    plugin.generateBundle.call(context, {}, {main: { type: 'chunk', moduleIds: [scoped] }})
    assert.ok(!files[1].source.includes('Nim test notice'))
  } finally {
    process.chdir(cwd)
    rmSync(root, { recursive: true, force: true })
  }
})

test('Ionic React shares the MIT notice only with the matching Ionic core release', () => {
  const cwd = process.cwd()
  const root = mkdtempSync(join(tmpdir(), 'nifoy-ionic-notices-'))
  try {
    process.chdir(root)
    writeFileSync('.generated.json', '[]')
    const repo = {url: 'git+https://github.com/ionic-team/ionic-framework.git'}
    const dirs = ['react', 'core'].map(name => resolve('node_modules/@ionic', name))
    const warnings = []
    const contents = []
    const context = {
      warn: text => warnings.push(text), getModuleIds: () => [],
      emitFile: file => contents.push(file.source)
    }
    for (const dir of dirs) mkdirSync(dir, {recursive: true})
    writeFileSync(join(dirs[0], 'package.json'), JSON.stringify({
      name: '@ionic/react', version: '8.1.0', license: 'MIT', repository: repo,
      dependencies: {'@ionic/core': '8.1.0'}
    }))
    writeFileSync(join(dirs[1], 'LICENSE'), 'Ionic license text')
    for (const version of ['8.1.0', '8.2.0']) {
      writeFileSync(join(dirs[1], 'package.json'), JSON.stringify({
        name: '@ionic/core', version, license: 'MIT', repository: repo
      }))
      thirdPartyNotices('').generateBundle.call(context, {}, {
        main: {type: 'chunk', moduleIds: dirs.map(dir => join(dir, 'index.js'))}
      })
    }
    assert.match(contents[0], /Ionic license text/)
    assert.match(contents[0], /same source release in @ionic\/core@8.1.0/)
    assert.equal(warnings.length, 1)
    assert.match(contents[1], /@ionic\/react@8.1.0 has no license text/)
  } finally {
    process.chdir(cwd)
    rmSync(root, {recursive: true, force: true})
  }
})
