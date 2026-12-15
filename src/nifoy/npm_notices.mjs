// Shared by the generated Vite config and the CLI's installed-package report.
import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { join, resolve } from 'node:path'

function packageDirectory(id) {
  const file = id.replaceAll('\\', '/').split('?')[0]
  const marker = '/node_modules/'
  const index = file.lastIndexOf(marker)
  if (index < 0 || file.startsWith('\0')) return
  const start = index + marker.length
  const parts = file.slice(start).split('/')
  return file.slice(0, start) + parts.slice(0, parts[0].startsWith('@') ? 2 : 1).join('/')
}

function npmNotices(directories, warn) {
  const notices = new Map()
  for (const dir of directories) {
    const manifest = join(dir, 'package.json')
    if (!existsSync(manifest)) {
      warn('No package metadata for ' + dir.replaceAll('\\', '/').split('/node_modules/').pop())
      continue
    }
    const pkg = JSON.parse(readFileSync(manifest, 'utf8'))
    const key = pkg.name + '@' + pkg.version
    if (notices.has(key)) continue
    const license = pkg.license?.type || pkg.license || pkg.licenses || 'unspecified'
    const label = typeof license === 'string' ? license : JSON.stringify(license)
    const files = readdirSync(dir, { withFileTypes: true })
      .filter(file => file.isFile() && /^(licen[cs]e|copying|notice|copyright)([._ -]|$)/i.test(file.name))
      .map(file => file.name).sort()
    const texts = []
    let hasLicense = false
    for (const file of files) {
      const text = readFileSync(join(dir, file), 'utf8').trim()
      if (!text) continue
      if (/^(licen[cs]e|copying)/i.test(file)) hasLicense = true
      texts.push(file + '\n' + text)
    }
    notices.set(key, { pkg, label, texts, hasLicense })
  }
  return [...notices.keys()].sort().map(key => {
    const { pkg, label, texts, hasLicense } = notices.get(key)
    if (!hasLicense) {
      const parent = [...notices.values()].find(item => {
        if (!item.hasLicense || item.pkg.version !== pkg.version || item.label !== label ||
            !pkg.repository?.url || item.pkg.repository?.url !== pkg.repository.url) return false
        // Ionic publishes the shared MIT text in core. React depends on that exact release.
        if (pkg.name === '@ionic/react' && item.pkg.name === '@ionic/core') {
          return label === 'MIT' && pkg.dependencies?.['@ionic/core'] === pkg.version &&
            pkg.repository.url === 'git+https://github.com/ionic-team/ionic-framework.git'
        }
        // Platform-specific binaries can share a source directory with their parent.
        return item.pkg.optionalDependencies?.[pkg.name] === pkg.version &&
          pkg.repository.directory && item.pkg.repository.directory === pkg.repository.directory
      })
      if (parent) {
        texts.push('No separate license file. See the notices for the same source release in ' +
          parent.pkg.name + '@' + parent.pkg.version + '.')
      } else {
        const message = key + ' has no license text in its package directory. Review its upstream notices.'
        warn(message)
        texts.push(message)
      }
    }
    return [key + ' (' + label + ')', ...texts].join('\n\n')
  })
}

export function installedNotices() {
  const lock = JSON.parse(readFileSync('package-lock.json', 'utf8'))
  const dirs = Object.keys(lock.packages)
    .filter(path => path.startsWith('node_modules/') && !path.split('/').includes('..') && existsSync(path))
    .map(path => resolve(path))
  console.log(npmNotices(dirs, console.warn).join('\n\n'))
}

export function thirdPartyNotices(nimLicense) {
  return {
    name: 'nifoy-third-party-notices',
    apply: 'build',
    generateBundle(_, bundle) {
      const dirs = new Set()
      const generated = new Set(JSON.parse(readFileSync('.generated.json', 'utf8'))
        .filter(path => /\.m?js$/.test(path)).map(path => resolve(path)))
      let usesNim = false
      for (const chunk of Object.values(bundle)) {
        if (chunk.type !== 'chunk') continue
        for (const id of chunk.moduleIds) {
          const dir = packageDirectory(id)
          if (dir) dirs.add(dir)
          if (id.includes('vite/modulepreload-polyfill')) dirs.add(resolve('node_modules/vite'))
          if (generated.has(resolve(id))) usesNim = true
        }
      }
      // Extracted styles and imported assets can be absent from JS chunks.
      for (const id of this.getModuleIds()) {
        if (!/\.(css|scss|sass|less|styl|svg|png|jpe?g|webp|woff2?|ttf|otf)(\?|$)/i.test(id)) continue
        const dir = packageDirectory(id)
        if (dir) dirs.add(dir)
      }
      const parts = ['Third-party licenses', ...npmNotices(dirs, message => this.warn(message))]
      if (usesNim) parts.push('Nim runtime (MIT)\n\n' + nimLicense.trim())
      const extra = resolve('../../THIRD_PARTY_NOTICES.txt')
      if (existsSync(extra)) {
        this.addWatchFile(extra)
        parts.push(readFileSync(extra, 'utf8').trim())
      }
      this.emitFile({ type: 'asset', fileName: 'THIRD_PARTY_LICENSES.txt', source: parts.join('\n\n') + '\n' })
    }
  }
}
